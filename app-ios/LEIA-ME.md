# Top Motorista — iPhone (iOS)

App do iPhone, irmão do Android. Usa **a mesma tela** (o HTML de `teste-motorista/`):
o iOS carrega essa página dentro de um WKWebView e fornece a ponte `Nativo`
nativamente, com os mesmos métodos do Android.

## O que já está pronto
- WKWebView com a mesma interface (`Sources/WebVC.swift` + `Resources/ponte.js`).
- Contagem de km/tempo **em segundo plano** com o GPS nativo (`Sources/Localizacao.swift`),
  porte fiel da regra do Android (`Sources/Medidor.swift` ← `Conta.java`).
- Envio da corrida e do recibo para a planilha, com fila offline
  (`Sources/Envio.swift` ← `Envio.java`). Mesmo token e mesmo `/exec`.
- Permissões e modo segundo plano em `Resources/Info.plist`
  (Localização "Sempre" + `UIBackgroundModes: location`).

## Diferença do iPhone
- **Não tem a janelinha flutuante** (valor por cima do Waze). A Apple não permite
  app nenhum ficar sobreposto a outro. A contagem em segundo plano funciona; o valor
  aparece quando o motorista abre o app. O bloco de "janelinha" some no iOS.

## Ainda falta para lançar (precisa de você)
1. **Conta Apple Developer** (US$ 99/ano) — sem ela não sobe na App Store.
2. **Teste num iPhone de verdade** antes de soltar (a contagem em segundo plano no iOS
   tem manhas da Apple; precisa validar em campo, como fizemos no Android).
3. **Ícone do app** (1024×1024) para a loja.

## Como compilar
Precisa de um Mac com Xcode e o [XcodeGen](https://github.com/yonsm/XcodeGen):

```bash
bash app-ios/build.sh     # copia a tela, gera o projeto e compila no simulador
```

Para a loja: abrir `TopMotorista.xcodeproj`, escolher o time Apple, gerar o
arquivo (Archive) e subir pelo TestFlight/App Store.

> A compilação automática (GitHub Actions, runner macOS) está configurada em
> `.github/workflows/ios.yml`, mas depende de máquina Mac disponível na conta.
