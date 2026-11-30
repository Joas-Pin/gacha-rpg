# Cloud Identity v0.0.27 (laboratório)
Cadastro por username ASCII normalizado, senha de pelo menos 12 caracteres e código de recuperação aleatório de 256 bits entregue somente na criação/recuperação/rotação explícita. Scrypt N=32768,r=8,p=3, salt de 128 bits e comparação em tempo constante; formato versionado. Escolhido em vez de Argon2id para manter Node 22 e evitar módulos nativos adicionais. Não há email, MFA, verificação de identidade ou armazenamento seguro de credenciais no dispositivo. Senha e tokens ficam em memória; não gravar em ConfigFile. Use somente credenciais exclusivas de teste. Recuperação por código de alta entropia de uso único, não por email; perder senha e código significa perder acesso. O código pode ser regenerado com sessão ativa e senha. A recuperação revoga todas as sessões anteriores.

## API
POST /v1/account/register e /login, /link, /recover, /recovery-code (todos sob /v1/account). JSON username/password; recover exige recovery_code, link exige bearer de convidado, recovery-code exige bearer + password. POST /v1/session/refresh com refresh_token. Access token 15 min, família de refresh com prazo fixo de 30 dias, rotação de uso único; reuso invalida família inteira. Logout revoga família ativa. Se resposta da rotação for perdida, faça login novamente; não repita um refresh possivelmente consumido. Sessões v1 de convidados mantêm seu prazo original até vinculação; vínculo preserva player_id, perfil, revisão e recibos e revoga tokens antigos. Não importar save offline.

## Atualização do container existente
A partir da branch v0.0.26, faça backup com o serviço parado, antes de iniciar a nova imagem. Não use docker compose down -v. Guarde a cópia em diretório privado e confira o conteúdo.
```bash
cd /opt/astral/gacha-rpg
(
umask 077
mkdir -p "$HOME/astral-backups"
docker compose stop astral
backup="$HOME/astral-backups/astral-v1-$(date +%Y%m%d-%H%M%S).tar.gz"
docker compose run -T --rm --no-deps --entrypoint tar astral -czf - -C /data . > "$backup" && tar -tzf "$backup"
)
```
Somente após conferir a cópia, troque a branch para feat/cloud-identity-account-management e rode docker compose up --build -d. GET /health deve retornar schema:2. O migration roda em transação, preserva players, sessions, receipts e acrescenta accounts/refresh_tokens. Imagem antiga não aceita schema 2; rollback exige restauração integral da cópia v1 em volume separado ou após parar todos os writers, perdendo alterações posteriores. Não restaure sobre serviço ativo.

## QA e limites
CI cobre migração de banco populado, vínculo, login, duplicatas, token replay/revogação, recuperação, restart, isolamento e integração Godot. Cliente mantém perfil online separado e só invocação online está integrada; as telas principais continuam offline. Rate limiting por IP, processo único e quota de recibos já existentes. Não há TLS configurado, armazenamento de segredo nativo, recuperação por email, política de retenção, implantação pública ou auditoria de segurança. Para VM, mantenha loopback e use túnel SSH para teste local; produção exigirá proxy HTTPS e revisão.

### Container startup permissions
The Dockerfile normalizes application source files to 0644 and directories to 0755 inside the image, with root ownership and the existing non-root runtime user. This permits startup even if the host checkout was created with umask 077. The database volume is unaffected. Keep restrictive umask scoped to the backup subshell; do not chmod the data directory or run as root to work around source permission errors.
