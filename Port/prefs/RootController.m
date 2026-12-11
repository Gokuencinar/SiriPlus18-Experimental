#import <UIKit/UIKit.h>
#import "SP18Settings.h"

@interface SP18RootController : UITableViewController
@property(nonatomic,copy) NSDictionary *settings;
@end

@implementation SP18RootController
- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }
// Optional hosting callbacks supplied by PreferenceLoader's Preferences host.
- (void)setRootController:(__unused id)controller {}
- (void)setParentController:(__unused id)controller {}
- (void)setSpecifier:(__unused id)specifier {}
- (void)viewDidLoad { [super viewDidLoad]; self.title = @"SiriPlus 18"; self.settings = SP18ReadSettings(); }
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; self.settings = SP18ReadSettings(); [self.tableView reloadData]; }
- (BOOL)usesAccount { return [self.settings[@"provider"] isEqualToString:@"chatgpt-account"]; }
- (NSInteger)numberOfSectionsInTableView:(__unused UITableView *)tableView { return [self usesAccount]?3:4; }
- (NSInteger)tableView:(__unused UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return section == 0 ? 2 : section == 1 ? ([self usesAccount]?1:4) : 1; }
- (NSString *)tableView:(__unused UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return @[@"Conversación experimental",@"Proveedor de IA",[self usesAccount]?@"Cuenta ChatGPT":@"Respuesta",@"Contexto"][section];
}
- (NSString *)tableView:(__unused UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) return @"La prueba local usa una respuesta fija y no se conecta a ningún proveedor. Activa Siri después de cambiar estas opciones.";
    if (section == 1) return [self usesAccount]?@"Usa la cuenta iniciada en la app oficial de ChatGPT. No requiere clave API. Integración experimental pendiente de validación.":@"La API es opcional y tiene su propia clave y cuota. Este modo no usa la suscripción de la cuenta de ChatGPT o Gemini. La clave se guarda en las preferencias y se envía por HTTPS al proveedor configurado.";
    if (section == 2) return @"Esta versión permite conversar. Las acciones de contactos, calendario y otras aplicaciones todavía no están disponibles.";
    return nil;
}
- (UITableViewCell *)tableView:(__unused UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)index {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    if (index.section == 0) {
        NSString *key = index.row == 0 ? @"enabled" : @"localTest";
        cell.textLabel.text = index.row == 0 ? @"Activar SiriPlus 18" : @"Prueba local (sin IA)";
        UISwitch *toggle = [UISwitch new]; toggle.on = [self.settings[key] boolValue]; toggle.tag = index.row;
        [toggle addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged]; cell.accessoryView = toggle;
    } else if (index.section == 1) {
        NSArray *labels = @[@"Proveedor",@"Modelo",@"Clave API",@"URL base OpenAI"];
        NSArray *keys = @[@"provider",@"model",@"apiKey",@"baseURL"];
        cell.textLabel.text = labels[index.row]; NSString *value = self.settings[keys[index.row]];
        cell.detailTextLabel.text = index.row == 2 ? (value.length ? @"Configurada" : @"Sin configurar") : (value.length ? value : @"Sin configurar");
        if (index.row==0) cell.detailTextLabel.text=[self usesAccount]?@"Cuenta ChatGPT":[value isEqualToString:@"gemini"]?@"Gemini API":@"OpenAI API";
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        cell.textLabel.text = [self usesAccount]?@"Cada pregunta inicia un chat nuevo":index.section == 2 ? @"Instrucciones" : @"Borrar conversación";
        cell.accessoryType = index.section == 2 && ![self usesAccount] ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
        if ([self usesAccount]) cell.selectionStyle=UITableViewCellSelectionStyleNone;
    }
    return cell;
}
- (void)toggle:(UISwitch *)toggle { SP18WriteSetting(toggle.tag == 0 ? @"enabled" : @"localTest",@(toggle.on)); self.settings = SP18ReadSettings(); }
- (void)edit:(NSString *)key title:(NSString *)title secret:(BOOL)secret {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.secureTextEntry = secret; field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.text = self.settings[key];
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    __weak SP18RootController *weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Guardar" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        SP18WriteSetting(key,[alert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"");
        weakSelf.settings = SP18ReadSettings(); [weakSelf.tableView reloadData];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)index {
    [tableView deselectRowAtIndexPath:index animated:YES];
    if (index.section == 1 && index.row == 0) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Proveedor" message:nil preferredStyle:UIAlertControllerStyleAlert];
        for (NSString *provider in @[@"chatgpt-account",@"openai",@"gemini"]) {
            NSString *title=[provider isEqualToString:@"chatgpt-account"]?@"Cuenta ChatGPT (sin API)":[provider isEqualToString:@"openai"]?@"OpenAI API (opcional)":@"Gemini API (opcional)";
            [alert addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
                SP18WriteSetting(@"provider",provider); SP18WriteSetting(@"workflowTest",@NO); self.settings = SP18ReadSettings(); [self.tableView reloadData];
            }]];
        }
        [alert addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    } else if (index.section == 1) {
        NSArray *keys = @[@"provider",@"model",@"apiKey",@"baseURL"];
        NSArray *titles = @[@"Proveedor",@"Identificador del modelo",@"Clave API",@"URL base HTTPS"];
        [self edit:keys[index.row] title:titles[index.row] secret:index.row == 2];
    } else if (index.section == 2 && ![self usesAccount]) [self edit:@"instructions" title:@"Instrucciones" secret:NO];
    else if (index.section == 3) { SP18WriteSetting(@"resetAt",@(NSDate.date.timeIntervalSince1970)); }
}
@end
