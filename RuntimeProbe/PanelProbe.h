#import <roothide.h>

static int SP18PanelProbe(void) {
    setbuf(stdout,NULL);
    puts("PANEL_PROBE\tOWN_PROCESS_ONLY");
    if(!dlopen("/System/Library/PrivateFrameworks/Preferences.framework/Preferences",RTLD_LAZY))return 78;
    NSString *directory=jbroot(@"/Library/PreferenceLoader/Preferences");
    NSString *bundleDirectory=jbroot(@"/Library/PreferenceBundles");
    printf("ENTRY_DIRECTORY_EXISTS\t%d\n",[NSFileManager.defaultManager fileExistsAtPath:directory]);
    BOOL library=dlopen(jbroot(@"/usr/lib/libprefs.dylib").fileSystemRepresentation,RTLD_LAZY)!=NULL;
    printf("LIBPREFS_LOADED\t%d\n",library);
    Class hostClass=NSClassFromString(@"PSListController");
    SEL selector=NSSelectorFromString(@"specifiersFromEntry:sourcePreferenceLoaderBundlePath:title:");
    Method method=class_getInstanceMethod(hostClass,selector);
    printf("ENTRY_METHOD_ABI\t%s\n",method?method_getTypeEncoding(method):"missing");
    BOOL valid=method && !strcmp(method_getTypeEncoding(method),"@40@0:8@16@24@32");
    for(NSString *name in @[@"SiriPlus18Prefs",@"ChoicyPrefs"]) {
        @try {
            NSString *path=[directory stringByAppendingPathComponent:[name stringByAppendingPathExtension:@"plist"]];
            NSDictionary *plist=[NSDictionary dictionaryWithContentsOfFile:path];
            NSDictionary *entry=plist[@"entry"];
            NSBundle *bundle=[NSBundle bundleWithPath:[bundleDirectory stringByAppendingPathComponent:[name stringByAppendingPathExtension:@"bundle"]]];
            printf("ENTRY\t%s\tparsed=%d\tbundle=%d\texecutable=%d\tcontroller=%d\n",name.UTF8String,
                [entry isKindOfClass:NSDictionary.class],bundle!=nil,bundle.executablePath!=nil,[entry[@"isController"] boolValue]);
            printf("PRINCIPAL_NAME\t%s\t%s\n",name.UTF8String,[[bundle objectForInfoDictionaryKey:@"NSPrincipalClass"] UTF8String]?:"missing");
            if(valid && entry) {
                id host=[[hostClass alloc] init];
                NSArray *specs=((id(*)(id,SEL,id,id,id))objc_msgSend)(host,selector,entry,directory,name);
                printf("SPECIFIER_COUNT\t%s\t%lu\n",name.UTF8String,(unsigned long)([specs isKindOfClass:NSArray.class]?specs.count:0));
                for(id spec in specs) {
                    Method cell=class_getInstanceMethod(object_getClass(spec),sel_registerName("cellType"));
                    printf("CELL_ABI\t%s\t%s\n",name.UTF8String,cell?method_getTypeEncoding(cell):"missing");
                    if(cell && !strcmp(method_getTypeEncoding(cell),"q16@0:8"))printf("CELL_TYPE\t%s\t%lld\n",name.UTF8String,((long long(*)(id,SEL))objc_msgSend)(spec,sel_registerName("cellType")));
                }
            }
        } @catch(NSException *exception) {
            // These operations inspect only package registration metadata.
            printf("PANEL_EXCEPTION\t%s\t%s\n",name.UTF8String,exception.name.UTF8String);
        }
    }
    return 0;
}

static int SP18OpenWebAccount(void) {
    if(getuid()!=501)return 77;
    CFStringRef domain=CFSTR("com.gokuencinar.siriplus18");
    CFPreferencesSetValue(CFSTR("webAccountNonce"),(__bridge CFStringRef)NSUUID.UUID.UUIDString,domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
    Boolean ok=CFPreferencesSynchronize(domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
    if(ok)CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),CFSTR("com.gokuencinar.siriplus18/changed"),NULL,NULL,true);
    printf("ACCOUNT_WINDOW_REQUESTED\t%d\n",ok);return ok?0:1;
}
