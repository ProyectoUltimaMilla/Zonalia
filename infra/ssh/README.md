# SSH con llaves y sin administrador directo (#34)

SSH sirve para administrar un nodo desde otra laptop por la VPN (por ejemplo, revisar la réplica en N3 sin ir a esa laptop). Se endurece así:

- Solo con llave Ed25519: la contraseña se rechaza aunque sea correcta.
- Sin entrar como root (macOS) ni como administrador directo.
- 3 intentos y 30 segundos para autenticarse; sin reenvío de puertos.
- El puerto 22 solo se abre desde la VPN (firewall, `infra/firewall/`).

## 1. Llave de quien administra (en tu laptop)

```powershell
ssh-keygen -t ed25519 -C "zonalia-TU_NOMBRE"
```

Acepta la ruta que propone y ponle una frase. La llave privada (`id_ed25519`) nunca sale de tu laptop; solo compartes `id_ed25519.pub`.

## 2. Servidor en el nodo

**Windows** (PowerShell como administrador):

```powershell
Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0
Copy-Item infra\ssh\sshd_zonalia.conf C:\ProgramData\ssh\sshd_zonalia.conf
# El Include va AL INICIO: sshd se queda con el primer valor que lee, y al final caería dentro del bloque "Match Group administrators".
$c = Get-Content C:\ProgramData\ssh\sshd_config; Set-Content C:\ProgramData\ssh\sshd_config (@("Include sshd_zonalia.conf") + $c)
# En Windows, las llaves de cuentas administradoras van en este archivo:
Add-Content C:\ProgramData\ssh\administrators_authorized_keys "LA_LLAVE_PUBLICA"
icacls C:\ProgramData\ssh\administrators_authorized_keys /inheritance:r /grant "Administradores:F" /grant "SYSTEM:F"
Start-Service sshd; Set-Service sshd -StartupType Automatic
```

Si `C:\ProgramData\ssh\sshd_config` no existe todavía, arranca y detén el servicio una vez (`Start-Service sshd; Stop-Service sshd`) antes de agregar el `Include`: Windows crea ese archivo la primera vez que arranca.

Si la cuenta del nodo **no es administradora** (`net localgroup Administradores` no la lista), Windows no lee `administrators_authorized_keys`: la llave va en la carpeta del usuario. Así se hizo en la laptop de N3 el 3 dic:

```powershell
New-Item -ItemType Directory -Force C:\Users\USUARIO\.ssh | Out-Null
Set-Content -Encoding ascii C:\Users\USUARIO\.ssh\authorized_keys "LA_LLAVE_PUBLICA"
icacls C:\Users\USUARIO\.ssh\authorized_keys /inheritance:r /grant "USUARIO:F" /grant "*S-1-5-18:F"
Restart-Service sshd
```

**macOS**: **Ajustes del Sistema → General → Compartir → Sesión remota** (activado, solo tu usuario) y luego:

```bash
# 000- para que se lea antes que 100-macos.conf: sshd se queda con el primer valor que lee.
sudo cp infra/ssh/sshd_zonalia.conf /etc/ssh/sshd_config.d/000-zonalia.conf
mkdir -p ~/.ssh && echo "LA_LLAVE_PUBLICA" >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys
sudo launchctl kickstart -k system/com.openssh.sshd
sudo sshd -T | grep -Ei '^(passwordauthentication|kbdinteractiveauthentication|permitrootlogin|maxauthtries)'
```

## 3. Prueba

Desde otra laptop por la VPN:

```powershell
ssh USUARIO@100.64.0.2                                                       # entra con la llave
ssh -o PubkeyAuthentication=no -o PreferredAuthentications=password USUARIO@100.64.0.2   # Permission denied (publickey)
```

Para copiar un archivo a un nodo Windows usa `scp -O` (el modo clásico de scp). El servidor de Windows no tiene SFTP activo, y el `scp` de macOS lo usa por omisión: sin `-O` falla con `subsystem request failed`.

```bash
scp -O archivo.txt USUARIO@100.64.0.3:archivo.txt
```
