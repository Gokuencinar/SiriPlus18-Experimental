// Bounded, read-only inspection of selected Apple framework methods in this
// helper process. No attach, writes, user objects, audio or credentials.
#include <mach/mach.h>
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <stdint.h>

static BOOL ReadOwnCode(uint64_t address,void *buffer,size_t size) {
    vm_size_t actual=0;
    return vm_read_overwrite(mach_task_self(),(vm_address_t)address,(vm_size_t)size,(vm_address_t)buffer,&actual)==KERN_SUCCESS && actual==size;
}
static uint64_t UntagCodePointer(const void *p) { return ((uint64_t)(uintptr_t)p)&UINT64_C(0x0000ffffffffffff); }
static int64_t SignBits(uint64_t value,unsigned bits) { return (int64_t)(value<<(64-bits))>>(64-bits); }
static NSString *ReadStaticName(uint64_t address) {
    vm_address_t region=(vm_address_t)address;vm_size_t size=0;
    vm_region_basic_info_data_64_t info={0};mach_msg_type_number_t count=VM_REGION_BASIC_INFO_COUNT_64;mach_port_t object=MACH_PORT_NULL;
    kern_return_t result=vm_region_64(mach_task_self(),&region,&size,VM_REGION_BASIC_INFO_64,(vm_region_info_t)&info,&count,&object);
    if(object!=MACH_PORT_NULL)mach_port_deallocate(mach_task_self(),object);
    if(result!=KERN_SUCCESS || address<region || address>=region+size || (info.protection&VM_PROT_WRITE))return nil;
    char name[192]={0};
    for(size_t n=0;n<sizeof(name)-1;n++) {
        if(!ReadOwnCode(address+n,&name[n],1))return nil;
        if(!name[n])return n?[NSString stringWithUTF8String:name]:nil;
        char c=name[n];if(!((c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='_'||c==':'||c=='-'))return nil;
    }
    return nil;
}
static NSString *DirectStaticName(uint32_t adrp,uint32_t add,uint64_t pc) {
    if((adrp&0x9f000000)!=0x90000000 || (add&0xffc00000)!=0x91000000 || ((add>>5)&31)!=(adrp&31))return nil;
    int64_t delta=SignBits((((uint64_t)(adrp>>5)&0x7ffff)<<2)|((adrp>>29)&3),21)*4096;
    return ReadStaticName((pc&~UINT64_C(4095))+delta+((add>>10)&4095));
}
static BOOL IsSelectorReference(uint64_t address,const struct mach_header_64 *header,intptr_t slide) {
    if (!header || header->magic!=MH_MAGIC_64 || header->ncmds>2048) return NO;
    const uint8_t *cursor=(const uint8_t *)(header+1),*end=cursor+header->sizeofcmds;
    for (uint32_t i=0;i<header->ncmds;i++) {
        const struct load_command *lc=(const struct load_command *)cursor;
        if (cursor+sizeof(*lc)>end || lc->cmdsize<sizeof(*lc) || cursor+lc->cmdsize>end) return NO;
        if (lc->cmd==LC_SEGMENT_64 && lc->cmdsize>=sizeof(struct segment_command_64)) {
            const struct segment_command_64 *seg=(const struct segment_command_64 *)lc;
            if (seg->nsects>(lc->cmdsize-sizeof(*seg))/sizeof(struct section_64)) return NO;
            const struct section_64 *sections=(const struct section_64 *)(seg+1);
            for(uint32_t s=0;s<seg->nsects;s++) if(strncmp(sections[s].sectname,"__objc_selrefs",16)==0) {
                uint64_t start=sections[s].addr+slide;
                if(address>=start && address+8<=start+sections[s].size)return YES;
            }
        }
        cursor+=lc->cmdsize;
    }
    return NO;
}
static NSString *SelectorAtCell(uint64_t cell,const struct mach_header_64 *header,intptr_t slide) {
    if(!IsSelectorReference(cell,header,slide))return nil;
    uint64_t pointer=0;if(!ReadOwnCode(cell,&pointer,sizeof(pointer)))return nil;
    pointer&=UINT64_C(0x0000ffffffffffff);
    char name[256]={0};
    for(size_t n=0;n<sizeof(name)-1;n++) {
        if(!ReadOwnCode(pointer+n,&name[n],1))return nil;
        if(!name[n])return n?[NSString stringWithUTF8String:name]:nil;
        char c=name[n];if(!((c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='_'||c==':'))return nil;
    }
    return nil;
}
static void ExportSpeechMethod(const char *className,const char *selector,size_t length) {
    Class cls=objc_getClass(className);Method method=cls?class_getInstanceMethod(cls,sel_registerName(selector)):NULL;
    const char *path=cls?class_getImageName(cls):NULL;
    if(!method||!path||strncmp(path,"/System/Library/PrivateFrameworks/",34)!=0||length>4096)return;
    uint64_t address=UntagCodePointer((const void *)method_getImplementation(method));
    Dl_info info={0};if(!dladdr((const void *)(uintptr_t)address,&info))return;
    const struct mach_header_64 *header=(const struct mach_header_64 *)info.dli_fbase;intptr_t slide=0;
    for(uint32_t n=0;n<_dyld_image_count();n++)if((const void *)_dyld_get_image_header(n)==info.dli_fbase){slide=_dyld_get_image_vmaddr_slide(n);break;}
    NSMutableData *code=[NSMutableData dataWithLength:length];if(!ReadOwnCode(address,code.mutableBytes,length))return;
    NSMutableArray *refs=[NSMutableArray array];const uint32_t *insns=code.bytes;
    for(size_t n=0;n+1<length/4;n++) {
        uint32_t adrp=insns[n],next=insns[n+1];
        NSString *constant=DirectStaticName(adrp,next,address+n*4);
        if(constant)[refs addObject:@{@"offset":@(n*4+4),@"constant":constant}];
        if((adrp&0x9f000000)==0x90000000 && (next&0xffc0001f)==0xf9400001 && ((next>>5)&31)==(adrp&31)) {
            int64_t pageDelta=SignBits((((uint64_t)(adrp>>5)&0x7ffff)<<2)|((adrp>>29)&3),21)*4096;
            uint64_t cell=((address+n*4)&~UINT64_C(4095))+pageDelta+(((next>>10)&4095)*8);
            NSString *name=SelectorAtCell(cell,header,slide);
            if(name)[refs addObject:@{@"offset":@(n*4+4),@"selector":name}];
        }
        if((adrp&0xfc000000)==0x94000000) {
            uint64_t target=address+n*4+SignBits(adrp&0x03ffffff,26)*4;Dl_info symbol={0};
            if(dladdr((const void *)(uintptr_t)target,&symbol)) {
                NSMutableDictionary *call=[@{@"offset":@(n*4),@"stubAddress":@(target)} mutableCopy];
                if(symbol.dli_sname && symbol.dli_saddr==(void *)(uintptr_t)target)call[@"symbol"]=@(symbol.dli_sname);
                uint32_t stub[8]={0};
                if(ReadOwnCode(target,stub,sizeof(stub))) {
                    call[@"stubBase64"]=[[NSData dataWithBytes:stub length:sizeof(stub)] base64EncodedStringWithOptions:0];
                    NSString *name=DirectStaticName(stub[0],stub[1],target);
                    if(!name && (stub[0]&0x9f00001f)==0x90000001 && (stub[1]&0xffc003ff)==0xf9400021) {
                        int64_t delta=SignBits((((uint64_t)(stub[0]>>5)&0x7ffff)<<2)|((stub[0]>>29)&3),21)*4096;
                        uint64_t cell=(target&~UINT64_C(4095))+delta+(((stub[1]>>10)&4095)*8);
                        name=SelectorAtCell(cell,header,slide);
                    }
                    if(name)call[@"selector"]=name;
                }
                [refs addObject:call];
            }
        }
    }
    NSDictionary *entry=@{@"class":@(className),@"selector":@(selector),@"encoding":@(method_getTypeEncoding(method)),@"address":@(address),@"codeBase64":[code base64EncodedStringWithOptions:0],@"references":refs};
    NSData *data=[NSJSONSerialization dataWithJSONObject:entry options:0 error:NULL];
    if(data)printf("CODEJSON\t%s\n",[[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] UTF8String]);
}
