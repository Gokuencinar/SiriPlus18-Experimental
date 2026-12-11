#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

static void check(const char *classname, const char * const *selectors) {
    Class cls = objc_getClass(classname);
    if (!cls) {
        printf("CLASS\t%s\tMISSING\n", classname);
        return;
    }
    const char *image = class_getImageName(cls);
    printf("CLASS\t%s\t%s\n", classname, image ? image : "<unknown>");
    for (unsigned int i = 0; selectors[i]; ++i) {
        SEL sel = sel_registerName(selectors[i]);
        Method m = class_getInstanceMethod(cls, sel);
        if (!m) {
            printf("METHOD\t%s\t%s\tMISSING\n", classname, selectors[i]);
            continue;
        }
        Class owner = cls;
        for (Class parent = class_getSuperclass(owner); parent;
             parent = class_getSuperclass(owner)) {
            if (class_getInstanceMethod(parent, sel) != m) break;
            owner = parent;
        }
        printf("METHOD\t%s\t%s\t%s\t%u\t%s\n", classname,
               selectors[i], method_getTypeEncoding(m),
               method_getNumberOfArguments(m), class_getName(owner));
    }
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
    if (argc == 2 && (strcmp(argv[1],"--enable-local-test")==0 || strcmp(argv[1],"--disable-local-test")==0)) {
        if (getuid()!=501) { puts("Run configuration as mobile"); return 77; }
        CFStringRef domain = CFSTR("com.gokuencinar.siriplus18");
        CFBooleanRef value = strcmp(argv[1],"--enable-local-test")==0 ? kCFBooleanTrue : kCFBooleanFalse;
        CFPreferencesSetValue(CFSTR("enabled"),value,domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
        CFPreferencesSetValue(CFSTR("localTest"),value,domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
        Boolean ok = CFPreferencesSynchronize(domain,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),CFSTR("com.gokuencinar.siriplus18/changed"),NULL,NULL,true);
        printf("CONFIGURATION_SYNC=%d\n",ok); return ok ? 0 : 1;
    }
    printf("PROBE\tSTARTED\n");
    fflush(0);
    const char *frameworks[] = {
        "/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices",
        "/System/Library/PrivateFrameworks/SAObjects.framework/SAObjects",
        "/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI",
        "/System/Library/PrivateFrameworks/ControlCenterUIKit.framework/ControlCenterUIKit",
        0
    };
    for (unsigned int i = 0; frameworks[i]; ++i) {
        void *handle = dlopen(frameworks[i], 1); /* RTLD_LAZY */
        const char *error = handle ? 0 : dlerror();
        printf("FRAMEWORK\t%s\t%s\n", frameworks[i],
               handle ? "LOADED" : (error ? error : "FAILED"));
        fflush(0);
    }
    const char *connection[] = {"_tellSpeechDelegateSpeechRecognized:",
        "_handleCommand:reply:", "_invokeRequestTimeoutForReason:",
        "_willFailRequestWithError:", "failRequestWithError:", "_connectionFailedWithError:",
        "_tellSpeechDelegateRecognitionDidFail:", "_tellSpeechDelegateRecordingDidFail:",
        "_extendExistingRequestTimeoutForReason:", "_pauseRequestTimeoutForReason:", "_resumeRequestTimeoutForReason:",
        "_extendRequestTimeoutForReason:durationInSeconds:",
        "startRequestWithText:", "speechDelegate", "delegate", 0};
    const char *controller[] = {"viewDidAppear:", "viewWillDisappear:",
        "_handleCommand:reply:", "preSynthTTSWithText:", "pushResponseWithText:",
        "startRequestWithText:", "setDialogPhase:", "session", 0};
    const char *recognized[] = {"recognition", "af_bestTextInterpretation", 0};
    const char *recognition[] = {"phrases", "utterances", 0};
    const char *interpretation[] = {"tokens", 0};
    const char *phrase[] = {"interpretations", 0};
    const char *token[] = {"text", 0};
    const char *tts[] = {"views", "setViews:", "text", "setText:", "speakableText", "setSpeakableText:", "setDialogStrings:",
        "setAceId:", "setRefId:", "setDialogPhase:", "setDisplayTarget:", 0};
    const char *cc[] = {"isSelected", "setSelected:", "iconGlyph", "selectedColor", 0};
    check("AFConnection", connection);
    check("AFUISiriViewController", controller);
    check("SASSpeechRecognized", recognized);
    check("SASRecognition", recognition);
    check("SASInterpretation", interpretation);
    check("SASPhrase", phrase);
    check("SASToken", token);
    check("SAUIAddViews", tts);
    check("SAUIAssistantUtteranceView", tts);
    check("CCUIToggleModule", cc);
    return 0;
    }
}
