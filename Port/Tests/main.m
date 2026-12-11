#import <Foundation/Foundation.h>
#import "SP18ResponseText.h"

int main(void) {
    @autoreleasepool {
        NSArray *cases=@[
            @[@"México: pingüino, ¿sí? ¡Niño! 👩🏽‍💻 中文 العربية",@"México: pingüino, ¿sí? ¡Niño! 👩🏽‍💻 中文 العربية"],
            @[@"Cafe\u0301",@"Café"],
            @[@"Respuesta. \uE200cite\uE202turn109216search0\uE202turn77search1\uE201",@"Respuesta."],
            @[@"Uno\uE200cite\uE202turn1search0\uE201; dos\uE200cite\uE202turn2search0\uE201.",@"Uno; dos."],
            @[@"Visita \uE200entity\uE202[\"city\",\"Málaga\",\"España\"]\uE201.",@"Visita Málaga."],
            @[@"Texto \uE200navlist\uE202fuentes\uE201 y \uE200image_group\uE202{}\uE201 fin",@"Texto  y  fin"],
            @[@"Texto \uE200cite\uE202turn123search",@"Texto"],
            @[@"  Línea 1  \n\n\nLínea 2\t \n",@"Línea 1\n\nLínea 2"],
            @[@"C#; a*b; `x_y`; https://example.com?q=á; \\(x+1\\)",@"C#; a*b; `x_y`; https://example.com?q=á; \\(x+1\\)"],
            @[@"\uE200entity\uE202invalid-json\uE201",@""],
            @[@"",@""]
        ];
        NSUInteger failed=0;
        for (NSUInteger i=0;i<cases.count;i++) {
            if (![SP18ReadableResponse(cases[i][0]) isEqualToString:cases[i][1]]) { failed++;printf("fixture %lu failed\n",(unsigned long)i); }
        }
        if (SP18ReadableResponse(nil)!=nil) failed++;
        printf("Response formatter: %lu cases, %lu failures\n",(unsigned long)cases.count+1,(unsigned long)failed);
        return failed?1:0;
    }
}
