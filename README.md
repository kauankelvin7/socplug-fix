# 🔧 SOCPlug Fix — WebSocket `wss://localhost` Failed

> **Solução completa para o erro de conexão WebSocket do SOCPlug (Sistema SOC) em ambientes Windows**

---

## 📋 Sobre este repositório

Este repositório documenta um problema real enfrentado em ambiente corporativo com o **SOCPlug** — plugin de captura biométrica do sistema **SOC (Sistema de Gestão de Saúde Ocupacional)** — e apresenta um script `.bat` de correção automática que resolve o problema do zero.

**Autor:** Kauan Kelvin Santos Barbosa  
**GitHub:** [@kauankelvin7](https://github.com/kauankelvin7)  
**Portfolio:** [kauankelvindev.vercel.app](https://kauankelvindev.vercel.app)

---

## 🐛 O Problema

Ao tentar realizar captura biométrica no sistema SOC, a página carrega indefinidamente e **nenhuma janela do SOCPlug abre**. No console do navegador (F12 → Network), a requisição WebSocket fica em **PENDING** para sempre.

### Erro no console do navegador

```
WebSocket connection to 'wss://localhost:8181/' failed
WebSocket connection to 'wss://localhost:8282/' failed
WebSocket connection to 'wss://localhost:8383/' failed
WebSocket connection to 'wss://localhost:8484/' failed
```

O código JavaScript do SOCPlug tenta conectar nas portas `8181 → 8282 → 8383 → 8484` em loop de retry. Se nenhuma responder, o carregamento nunca termina.

### Sintomas observados

- ✅ Funciona normalmente em alguns PCs
- ❌ Carrega infinito em outros PCs da mesma rede
- ❌ Serviço do SOCPlug **não aparece** no `services.msc`
- ❌ Nenhuma porta 818x/828x/838x/848x ouvindo no `netstat`
- ❌ O arquivo `.jnlp` abre uma janela de ajuda do `javaws` em vez do SOCPlug

---

## 🔍 Diagnóstico

### Por que funciona em alguns PCs e não em outros?

Após análise comparativa entre um PC funcional e os PCs com problema, a causa raiz foi identificada:

**A associação do arquivo `.jnlp` estava incorreta.**

| PC com problema | PC funcional |
|---|---|
| `.jnlp` → `javaws.exe` (legado) | `.jnlp` → `jp2launcher.exe -securejws` |
| Serviço SOCPlug: **ausente** | Serviço SOCPlug: **presente e rodando** |
| Portas 8181-8484: **fechadas** | Portas: **abertas após execução do JNLP** |

### A flag `-securejws` é o ponto crítico

O SOCPlug utiliza o **Java Web Start** via `jp2launcher.exe` com a flag **`-securejws`**. Sem essa flag:

- O Java abre normalmente mas **não registra o serviço Windows**
- As portas WebSocket nunca sobem
- O plugin não se comunica com o navegador

```
# ERRADO (não registra o serviço)
"C:\...\javaws.exe" "%1"

# CORRETO (registra o serviço e sobe as portas)
"C:\...\jp2launcher.exe" -securejws "%1"
```

### Causas secundárias comuns

Além da associação incorreta, outros fatores podem impedir o funcionamento:

1. **Java 8 ausente ou versão incompatível** — o Java Web Start foi removido do Java 11+. Apenas o **JRE 8** possui o `jp2launcher.exe`
2. **Cache Java corrompido** — tentativas anteriores com configuração errada deixam entradas inválidas no cache
3. **Firewall bloqueando as portas** 8181-8484
4. **Horário do sistema incorreto** — a validação de certificado do Java falha silenciosamente com horário errado
5. **`deployment.properties` ausente ou sem exceções** de segurança para `localhost`

---

## ✅ Solução

### Script de correção automática

O script `socplug_fix.bat` realiza todas as correções automaticamente:

```
socplug-fix/
├── socplug_fix.bat     ← Script principal (executar como Admin)
├── SocPlug.jnlp        ← Coloque aqui o JNLP do SOCPlug (baixe do portal SOC)
└── README.md           ← Este arquivo
```

### Como usar

1. **Baixe** o `socplug_fix.bat` deste repositório
2. **Coloque** o arquivo `SocPlug.jnlp` na mesma pasta (baixe do portal do SOC)
3. **Clique com botão direito** no `.bat` → **Executar como administrador**
4. Aguarde o script completar todas as etapas
5. Recarregue a página do SOC no navegador e teste a biometria

### O que o script faz

| Etapa | Ação |
|---|---|
| 1 | Sincroniza o horário com servidores NTP do Brasil (`a.ntp.br`) |
| 2 | Localiza o `jp2launcher.exe` do JRE 8 instalado (ou instala via Chocolatey) |
| 3 | **Corrige a associação `.jnlp`** no registro do Windows com `-securejws` |
| 4 | Limpa o cache Java corrompido |
| 5 | Configura `deployment.properties` para todos os perfis de usuário |
| 6 | Cria regras de firewall para as portas 8181, 8282, 8383 e 8484 |
| 7 | Executa o `SocPlug.jnlp` automaticamente e aguarda as portas subirem |

---

## 🛠️ Correção manual (passo a passo)

Se preferir corrigir manualmente sem o script:

### 1. Verificar Java 8

```cmd
java -version
```

Deve mostrar `1.8.x`. Se não, baixe o JRE 8 em [java.com](https://www.java.com/pt-BR/download/).

### 2. Localizar jp2launcher.exe

```cmd
dir /s /b "%ProgramFiles(x86)%\Java\jre1.8*\bin\jp2launcher.exe"
```

Anote o caminho completo (ex: `C:\Program Files (x86)\Java\jre1.8.0_471\bin\jp2launcher.exe`).

### 3. Corrigir associação no registro

Abra o **CMD como Administrador** e execute (substituindo pelo caminho real do `jp2launcher.exe`):

```cmd
reg add "HKCR\.jnlp" /ve /d "JNLPFile" /f
reg add "HKCR\JNLPFile\shell\open\command" /ve /d "\"C:\Program Files (x86)\Java\jre1.8.0_471\bin\jp2launcher.exe\" -securejws \"%1\"" /f
reg add "HKLM\SOFTWARE\Classes\.jnlp" /ve /d "JNLPFile" /f
reg add "HKLM\SOFTWARE\Classes\JNLPFile\shell\open\command" /ve /d "\"C:\Program Files (x86)\Java\jre1.8.0_471\bin\jp2launcher.exe\" -securejws \"%1\"" /f
```

### 4. Verificar resultado

```cmd
assoc .jnlp
ftype JNLPFile
```

Saída esperada:
```
.jnlp=JNLPFile
JNLPFile="C:\Program Files (x86)\Java\jre1.8.0_471\bin\jp2launcher.exe" -securejws "%1"
```

### 5. Liberar firewall

```cmd
netsh advfirewall firewall add rule name="SOCPlug_8181" protocol=TCP dir=in localport=8181 action=allow enable=yes
netsh advfirewall firewall add rule name="SOCPlug_8282" protocol=TCP dir=in localport=8282 action=allow enable=yes
netsh advfirewall firewall add rule name="SOCPlug_8383" protocol=TCP dir=in localport=8383 action=allow enable=yes
netsh advfirewall firewall add rule name="SOCPlug_8484" protocol=TCP dir=in localport=8484 action=allow enable=yes
```

### 6. Executar o JNLP

Execute com botão direito → Abrir com → Java Web Start (ou via CMD):

```cmd
"C:\Program Files (x86)\Java\jre1.8.0_471\bin\jp2launcher.exe" -securejws "C:\caminho\SocPlug.jnlp"
```

### 7. Confirmar que as portas subiram

```cmd
netstat -ano | findstr "8181\|8282\|8383\|8484"
```

Deve aparecer `LISTENING` em pelo menos uma porta.

---

## 🌐 Contexto técnico

### Como o SOCPlug funciona

```
Navegador
    │
    ├─ Tenta wss://localhost:8181  ← WebSocket seguro
    ├─ Tenta wss://localhost:8282
    ├─ Tenta wss://localhost:8383
    └─ Tenta wss://localhost:8484
              │
              ▼
        SOCPlug Service (Windows Service)
              │
              ▼
        jp2launcher.exe (Java Web Start)
              │
              ▼
        SocPlug.jnlp → baixa e executa o plugin
```

O serviço Windows do SOCPlug **só é registrado** quando o `jp2launcher.exe` executa o `.jnlp` com a flag `-securejws`. Sem ela, o processo Java abre mas não registra o serviço nem sobe as portas WebSocket.

### Versões testadas

| Componente | Versão |
|---|---|
| Sistema Operacional | Windows 10 / Windows 11 |
| Java | JRE 8u251 – 8u471 |
| Navegador | Chrome, Edge |
| Sistema SOC | Portal Web (cad011.do) |

### Nota sobre descontinuação

O SOCPlug foi oficialmente descontinuado em favor do **SOCSign** (extensão Chrome). Porém, alguns módulos do sistema SOC ainda utilizam ambos simultaneamente. Este script foi desenvolvido para ambientes em transição onde o SOCPlug ainda é necessário.

---

## 📁 Arquivos

| Arquivo | Descrição |
|---|---|
| `socplug_fix.bat` | Script de correção automática (executar como Admin) |
| `README.md` | Esta documentação |

---

## 🤝 Contribuições

Se você encontrou variações deste problema ou testou em versões diferentes do Java/Windows, sinta-se à vontade para abrir uma **Issue** ou **Pull Request**.

---

## 📄 Licença

MIT — use, modifique e distribua à vontade.

---

<div align="center">

**Desenvolvido por [Kauan Kelvin](https://github.com/kauankelvin7)**  
*Fullstack Developer & Software Engineering Student*

Se este repositório te ajudou, deixa uma ⭐

</div>
