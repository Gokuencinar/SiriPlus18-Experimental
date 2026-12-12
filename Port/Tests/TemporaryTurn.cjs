// Exercise the script that is actually compiled into the tweak. No network.
const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict");
const lines=fs.readFileSync(__dirname+"/../SP18TemporaryScript.h","utf8").split(/\r?\n/);
const body=lines.filter(x=>x.trim().startsWith('@"')).map(x=>JSON.parse(x.trim().slice(1).replace(/;$/,""))).join("");
const fn=new vm.Script("(function(action,prompt){"+body+"})(action,prompt)");
function page(){
    const ui={off:true,title:true,count:0,rows:[],done:false};
    const visible={getClientRects:()=>[{}],closest:()=>null};
    const editor={...visible,isContentEditable:true,innerText:"",focus(){}};
    const button={...visible,dataset:{testid:"send-button"},getAttribute:k=>k==="aria-label"?ui.name:k==="type"?ui.type:null,click:()=>ui.count++};
    ui.button=button;
    ui.buttons=[button];
    const main={
        querySelector:s=>s==="[data-message-author-role]"?ui.rows[0]:s.includes("copy-turn")?ui.done:null,
        querySelectorAll:s=>s==="[data-message-author-role]"?ui.rows:s.includes("#prompt-textarea")?[editor]:ui.buttons
    };
    const document={
        querySelector:s=>s==="main"?main:null,
        querySelectorAll:s=>s.includes("button")?(ui.transition?[]:[{...visible,getAttribute:()=>ui.off?"Desactivar chat temporal":"Activar chat temporal"}]):
            (s.includes("header")?ui.banner:ui.title)?[{...visible,innerText:"Chat temporal"}]:[],
        execCommand:(_op,_show,text)=>editor.innerText=text
    };
    const context=vm.createContext({document,location:new URL("https://chatgpt.com/?temporary-chat=true"),getComputedStyle:()=>({visibility:"visible"})});
    ui.prompt="¿Cuánto es 2 + 2? <texto> \"prueba\"";
    ui.run=action=>{context.action=action;context.prompt=ui.prompt;return fn.runInContext(context)};
    ui.editor=editor;ui.location=context.location;
    return ui;
}
for(const change of [p=>p.off=false,p=>p.title=false,p=>p.location.pathname="/c/saved",p=>p.location.hostname="chatgpt.com.example.org",p=>p.rows=[{}]]){
    const p=page(); change(p);assert.notEqual(p.run("prepare").step,"ready");assert.equal(p.editor.innerText,"");assert.equal(p.count,0);
}
for(const change of [p=>p.off=false,p=>p.rows=[{}],p=>p.editor.innerText="Distinto"]){
    const p=page();p.run("prepare");p.run("fill");change(p);assert.equal(p.run("submit").step,"blocked");assert.equal(p.count,0);
}
for(const name of ["Enviar mensaje","Enviar instrucción","Send prompt","Enviar","Enviar consulta","Dictar","Iniciar modo de voz","Detener","Compartir",null]){
    const p=page();p.button.dataset={};p.name=name;
    p.run("prepare");p.run("fill");p.run("submit");
    assert.equal(p.count,/^(Enviar|Send)/.test(name)?1:0);
}
for(const disabled of [true,false]){
    const p=page();p.button.disabled=disabled;
    if(!disabled)p.buttons.push({...p.button});
    p.run("prepare");p.run("fill");p.run("submit");assert.equal(p.count,0);
}
const mobile=page();mobile.button.dataset={};mobile.type="submit";
const form={querySelectorAll:()=>mobile.buttons};
mobile.editor.closest=()=>form;mobile.button.form=form;
mobile.run("prepare");mobile.run("fill");mobile.run("submit");assert.equal(mobile.count,1);
mobile.location.pathname="/c/first";assert.equal(mobile.run("response").step,"waiting");
mobile.location.pathname="/c/different";assert.equal(mobile.run("response").step,"blocked");
for(const path of ["/auth","/c/chat/other","/g/assistant","/share/example"]){
    const b=page();b.run("prepare");b.run("fill");b.run("submit");
    b.location.pathname=path;assert.equal(b.run("response").step,"blocked");
}
const early=page();early.run("prepare");early.run("fill");early.location.pathname="/c/existing";
assert.equal(early.run("submit").step,"blocked");assert.equal(early.count,0);
const p=page();assert.equal(p.run("prepare").step,"ready");assert.equal(p.run("fill").step,"entered");
assert.equal(p.editor.innerText,p.prompt);assert.equal(p.run("submit").step,"sent");p.run("submit");assert.equal(p.count,1);
p.title=false;
const turn={querySelector:()=>null,querySelectorAll:()=>p.done?[{dataset:{},getAttribute:()=>"Copiar"}]:[]};
p.rows=[{getAttribute:()=>"user",innerText:p.prompt},{getAttribute:()=>"assistant",innerText:"4",querySelector:()=>null,closest:()=>turn,contains:()=>!!p.code}];
assert.equal(p.run("response").step,"waiting");p.done=true;p.off=false;assert.equal(p.run("response").step,"blocked");
p.off=true;p.rows[0].innerText="Otra pregunta";assert.equal(p.run("response").step,"blocked");
p.rows[0].innerText=p.prompt;p.code=true;assert.equal(p.run("response").step,"waiting");p.code=false;
p.location.pathname="/c/temp-123";p.transition=true;assert.equal(p.run("response").reason,"temporary-header");
p.banner=true;p.transition=false;p.off=false;assert.equal(p.run("response").step,"blocked");
p.transition=true;
assert.equal(p.run("response").text,"4");assert.equal(p.run("response").step,"blocked");
console.log("Passed: privacy, empty chat, changed state, one send, exact question and completed reply.");
