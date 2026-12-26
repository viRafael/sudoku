# Cópia segura da chave de assinatura

A chave prova que uma atualização veio de você. Sem ela, ninguém consegue
publicar uma versão que instale por cima do Sudoku que já está nos celulares.

**Nunca** cole a chave, as senhas ou o texto em base64 numa conversa, num commit
ou numa issue. Os comandos abaixo não mostram as senhas: o `keytool` pergunta e
não exibe o que você digita.

## 1. Ache o arquivo original

O [CONTRIBUTING](../../CONTRIBUTING.md#chave-de-assinatura) manda criar a chave
em `~/sudoku-upload.jks`. Em 26/12/2026 não havia nenhum `.jks` na pasta pessoal
do computador de desenvolvimento. Procure em pendrive, nuvem, outro computador e
no gerenciador de senhas.

O secret `ANDROID_KEYSTORE_BASE64` do GitHub também tem a chave, mas **o GitHub
não deixa ler um secret de volta**. Ele serve para assinar, não como cópia. Se
for a única que resta, não apague nem substitua o secret: dá para recuperá-la
com um workflow feito só para isso, que a entregue já criptografada.

## 2. Confirme que é a chave certa

Troque o caminho pelo do seu arquivo:

```bash
keytool -list -v -keystore ~/sudoku-upload.jks -alias upload
```

Anote a linha `SHA256:`. Ela é pública e pode ser guardada em qualquer lugar.
Baixe o `sudoku-1.0.1.aab` da
[release](https://github.com/viRafael/sudoku/releases/tag/v1.0.1) e compare:

```bash
keytool -printcert -jarfile ~/Downloads/sudoku-1.0.1.aab
```

Os dois `SHA256` precisam ser iguais. Se forem diferentes, pare: não é a chave
do app publicado.

## 3. Faça duas cópias, em lugares diferentes

1. **Gerenciador de senhas:** anexe o `.jks` a um item e guarde ali as duas
   senhas e o nome da chave (`upload`).
2. **Pendrive guardado fora de casa ou do computador:** um arquivo criptografado.
   O comando pede uma senha nova; guarde-a no gerenciador, não no pendrive.

```bash
gpg --symmetric --cipher-algo AES256 --output ~/sudoku-upload.jks.gpg ~/sudoku-upload.jks
```

Copie o `.jks.gpg` para o pendrive. Não deixe a senha junto do arquivo.

## 4. Teste a cópia

Uma cópia que nunca foi aberta não conta. Restaure a do pendrive num arquivo
novo:

```bash
gpg --output ~/teste-chave.jks --decrypt /caminho/do/pendrive/sudoku-upload.jks.gpg
```

```bash
keytool -list -v -keystore ~/teste-chave.jks -alias upload
```

O `SHA256` tem que ser o mesmo do passo 2, e as senhas têm que ser as que você
guardou. Depois, apague só o arquivo de teste:

```bash
rm ~/teste-chave.jks
```

## 5. Na Play Store: envie esta mesma chave

Num app novo, o Google cria outra chave por padrão. Se você aceitar, quem tem o
APK do GitHub não consegue atualizar pela loja: precisa desinstalar e perde a
partida.

Para evitar isso, antes do primeiro teste escolha **Alterar a chave de assinatura
do app** e envie esta. O Play Console oferece uma ferramenta (PEPK) que
criptografa a chave antes do envio. Depois, cadastre uma chave de upload separada:
se ela vazar ou se perder, dá para trocá-la.

A troca só é possível antes do teste aberto ou da produção, e a chave não pode
ser baixada de volta. As cópias do passo 3 continuam necessárias.

Fontes, consultadas em 26/12/2026:
[Assinatura de apps do Google Play](https://support.google.com/googleplay/android-developer/answer/9842756?hl=en) e
[Assinar o app](https://developer.android.com/studio/publish/app-signing).
