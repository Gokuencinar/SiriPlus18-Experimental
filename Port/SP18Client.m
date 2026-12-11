#import "SP18Client.h"
#import "SP18AccountClient.h"

@interface SP18Client ()
@property(nonatomic,strong) NSURLSession *session;
@property(nonatomic,strong) NSURLSessionDataTask *task;
@property(nonatomic,strong) NSMutableArray<NSDictionary *> *history;
@property(nonatomic,copy) NSString *contextConfiguration;
@property(nonatomic) NSUInteger generation;
@property(nonatomic,strong) SP18AccountClient *account;
@end

static NSError *SP18Error(NSInteger code, NSString *message) {
    return [NSError errorWithDomain:@"SiriPlus18" code:code userInfo:@{NSLocalizedDescriptionKey:message}];
}

@implementation SP18Client
- (instancetype)init {
    if ((self = [super init])) _history = [NSMutableArray array];
    return self;
}
- (void)cancel {
    NSAssert(NSThread.isMainThread, @"Main queue required");
    self.generation++;
    [self.account cancel];self.account=nil;
    [self.task cancel]; self.task = nil;
    [self.session invalidateAndCancel]; self.session = nil;
}
- (void)reset { [self cancel]; [self.history removeAllObjects]; self.contextConfiguration = nil; }
- (void)URLSession:(__unused NSURLSession *)session task:(__unused NSURLSessionTask *)task
    willPerformHTTPRedirection:(__unused NSHTTPURLResponse *)response newRequest:(__unused NSURLRequest *)request
    completionHandler:(void (^)(NSURLRequest *))completionHandler {
    // Keep credentials at the explicitly configured endpoint; no redirects.
    completionHandler(nil);
}
- (void)request:(NSString *)prompt settings:(NSDictionary *)settings completion:(SP18Completion)completion {
    NSAssert(NSThread.isMainThread, @"Main queue required");
    [self cancel];
    NSUInteger generation = self.generation;
    if ([settings[@"localTest"] boolValue]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            if (self.generation == generation) completion(@"Prueba local de SiriPlus 18 completada. Esta respuesta no utiliza inteligencia artificial.", nil);
        });
        return;
    }
    if ([settings[@"provider"] isEqualToString:@"chatgpt-account"]) {
        if (!prompt.length || prompt.length>12000) { completion(nil,SP18Error(2,@"La consulta está vacía o es demasiado larga."));return; }
        self.account=[SP18AccountClient new];self.account.eventHandler=self.eventHandler;
        [self.account request:prompt fixture:[settings[@"workflowTest"] boolValue] completion:completion];
        return;
    }
    NSString *key = [settings[@"apiKey"] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet], *model = settings[@"model"];
    if (!key.length || !model.length) { completion(nil, SP18Error(1,@"Configura la clave API y el modelo en Ajustes.")); return; }
    if ([key rangeOfCharacterFromSet:NSCharacterSet.newlineCharacterSet].location != NSNotFound) { completion(nil,SP18Error(1,@"La clave API contiene un salto de línea no válido.")); return; }
    if (!prompt.length || prompt.length > 12000) { completion(nil,SP18Error(2,@"La consulta está vacía o es demasiado larga.")); return; }
    NSString *provider = settings[@"provider"];
    BOOL gemini = [provider isEqualToString:@"gemini"];
    NSString *baseURL = settings[@"baseURL"];
    NSString *configuration = [@[provider,model,baseURL,settings[@"instructions"],key] componentsJoinedByString:@"\n"];
    if (![configuration isEqualToString:self.contextConfiguration]) {
        [self.history removeAllObjects]; self.contextConfiguration = configuration;
    }
    NSMutableDictionary *body = [NSMutableDictionary dictionary];
    NSURL *url = nil;
    if (gemini) {
        NSCharacterSet *invalid = [[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_."] invertedSet];
        if ([model rangeOfCharacterFromSet:invalid].location != NSNotFound) { completion(nil,SP18Error(3,@"El identificador del modelo Gemini no es válido.")); return; }
        url = [NSURL URLWithString:[NSString stringWithFormat:@"https://generativelanguage.googleapis.com/v1beta/models/%@:generateContent",model]];
        NSMutableArray *contents = [NSMutableArray array];
        for (NSDictionary *message in self.history) {
            [contents addObject:@{@"role":[message[@"role"] isEqualToString:@"assistant"] ? @"model" : @"user",
                @"parts":@[@{@"text":message[@"content"]}]}];
        }
        [contents addObject:@{@"role":@"user", @"parts":@[@{@"text":prompt}]}];
        body[@"contents"] = contents;
        if ([settings[@"instructions"] length]) body[@"system_instruction"] = @{@"parts":@[@{@"text":settings[@"instructions"]}]};
    } else {
        NSURLComponents *base = [NSURLComponents componentsWithString:baseURL];
        if (![base.scheme.lowercaseString isEqualToString:@"https"] || !base.host.length || base.user || base.password || base.query || base.fragment) {
            completion(nil,SP18Error(4,@"La URL base debe usar HTTPS y no incluir credenciales, consulta ni fragmento.")); return;
        }
        NSString *path = base.path ?: @"";
        while ([path hasSuffix:@"/"]) path = [path substringToIndex:path.length-1];
        base.path = [path stringByAppendingString:@"/chat/completions"]; url = base.URL;
        NSMutableArray *messages = [NSMutableArray array];
        if ([settings[@"instructions"] length]) [messages addObject:@{@"role":@"system",@"content":settings[@"instructions"]}];
        [messages addObjectsFromArray:self.history];
        [messages addObject:@{@"role":@"user",@"content":prompt}];
        body[@"model"] = model; body[@"messages"] = messages; body[@"stream"] = @NO;
    }
    NSError *jsonError = nil;
    NSData *encoded = [NSJSONSerialization dataWithJSONObject:body options:0 error:&jsonError];
    if (!encoded || !url) { completion(nil,SP18Error(5,@"No se ha podido preparar la solicitud.")); return; }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.HTTPMethod = @"POST"; request.HTTPBody = encoded; request.timeoutInterval = 20;
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    if (gemini) [request setValue:key forHTTPHeaderField:@"x-goog-api-key"];
    else [request setValue:[@"Bearer " stringByAppendingString:key] forHTTPHeaderField:@"Authorization"];
    NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.timeoutIntervalForRequest = 20; config.timeoutIntervalForResource = 25;
    config.HTTPCookieStorage = nil; config.URLCache = nil; config.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    self.session = [NSURLSession sessionWithConfiguration:config delegate:self delegateQueue:nil];
    __weak SP18Client *weakSelf = self;
    self.task = [self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSString *answer = nil; NSError *failure = nil;
        NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        if (error) failure = SP18Error(6,@"No se ha podido completar la conexión con el proveedor.");
        else if (status < 200 || status >= 300) failure = SP18Error(status,[NSString stringWithFormat:@"El proveedor ha respondido con el código HTTP %ld. Revisa el modelo, la clave y la cuota.",(long)status]);
        else if (data.length > 2*1024*1024) failure = SP18Error(7,@"La respuesta del proveedor es demasiado grande.");
        else {
            id json = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
            if ([json isKindOfClass:NSDictionary.class]) {
                if (gemini) {
                    NSArray *candidates = [json[@"candidates"] isKindOfClass:NSArray.class] ? json[@"candidates"] : nil;
                    NSDictionary *candidate = [candidates.firstObject isKindOfClass:NSDictionary.class] ? candidates.firstObject : nil;
                    NSDictionary *content = [candidate[@"content"] isKindOfClass:NSDictionary.class] ? candidate[@"content"] : nil;
                    NSArray *parts = [content[@"parts"] isKindOfClass:NSArray.class] ? content[@"parts"] : nil;
                    NSMutableArray *texts = [NSMutableArray array];
                    for (id part in parts) if ([part isKindOfClass:NSDictionary.class] && [part[@"text"] isKindOfClass:NSString.class]) [texts addObject:part[@"text"]];
                    answer = [texts componentsJoinedByString:@"\n"];
                } else {
                    NSArray *choices = [json[@"choices"] isKindOfClass:NSArray.class] ? json[@"choices"] : nil;
                    NSDictionary *choice = [choices.firstObject isKindOfClass:NSDictionary.class] ? choices.firstObject : nil;
                    NSDictionary *message = [choice[@"message"] isKindOfClass:NSDictionary.class] ? choice[@"message"] : nil;
                    if ([message[@"content"] isKindOfClass:NSString.class]) answer = message[@"content"];
                }
            }
            answer = [answer stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if (!answer.length || answer.length > 24000) { answer = nil; failure = SP18Error(8,@"El proveedor no ha devuelto una respuesta de texto válida."); }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            SP18Client *client = weakSelf;
            if (!client || client.generation != generation) return;
            client.task = nil; [client.session finishTasksAndInvalidate]; client.session = nil;
            if (answer.length) {
                [client.history addObject:@{@"role":@"user",@"content":prompt}];
                [client.history addObject:@{@"role":@"assistant",@"content":answer}];
                while (client.history.count > 8) [client.history removeObjectsInRange:NSMakeRange(0,2)];
            }
            completion(answer,failure);
        });
    }];
    [self.task resume];
}
@end
