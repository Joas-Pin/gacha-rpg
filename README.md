# Astral: Crônicas

RPG 2D mobile offline de combate 4v4 por turnos, desenvolvido com Godot 4.5.2 e GDScript. Beta de teste v0.0.41.

## Local development
Godot 4.5.2 stable with matching templates. Run `bash tools/prepare_client.sh /path/to/godot4.5.2` before launching a fresh checkout. For Android 15 / 16 KB emulator exports, select the separate Android Emulator preset. See [Android compatibility and rollback](docs/BETA_QUALIFICATION.md#android-compatibility-hardening-v0040).

## Playtest
Os workflows Game CI e Android debug APK publicam os builds Web e APK de teste, com manifestos de versão, commit, tamanho e SHA-256. A aprovação da CI não substitui testes em aparelhos reais. APK debug não é versão de loja; preserve um backup portátil antes de trocar assinaturas.

Veja [Beta readiness](docs/BETA_READINESS.md) para escopo, histórico e critérios de distribuição. Sem monetização, invocações pagas ou coleta de dados no cliente offline. O laboratório online é opcional e mantém progresso remoto separado. [Arquitetura Live Service](docs/LIVE_SERVICE.md).

[Guia para beta testers](docs/BETA_PLAYTEST.md): instalação, backup, diagnóstico local e checklist de validação em aparelhos reais.

[Identidade e atualização do container](docs/CLOUD_IDENTITY.md): backup obrigatório antes de migrar o banco v1 para v2.

[Gameplay online](docs/CLOUD_GAMEPLAY.md): seleção de modo, campanha autoritativa e progressão remota.

[Online replay e desafios](docs/ONLINE_REPLAY.md): reprodução cinematográfica, invocação múltipla e endgame autoritativo.

[Eventos e banners dinâmicos](docs/LIVE_EVENTS.md): migração SQLite v3, publicação por CLI e calendário UTC.

[Aliança, guildas e arena](docs/SOCIAL_ARENA.md): adesão opcional, classificação mensal e combate PvP assíncrono.

[Infraestrutura e segurança](docs/PRODUCTION_READINESS.md): staging isolado, métricas, moderação e recuperação de dados. Não é autorização de implantação pública.

[Laboratório de escalabilidade](docs/DATA_SCALABILITY.md): cópia PostgreSQL verificada, fila durável de simulações, Redis, Grafana, retenção de recibos e testes autenticados.

[Backend autoritativo PostgreSQL](docs/AUTHORITATIVE_BACKEND.md): laboratório isolado com ativação explícita, réplicas da API, comandos duráveis e cliente Godot assíncrono. SQLite continua padrão.

[Desempenho e preparação operacional](docs/DISTRIBUTED_PERFORMANCE.md): atualização do Authority Lab, simulações PvE concorrentes, Redis Streams, métricas, permissões, backups e benchmark.

[Persistência nativa e critérios de publicação](docs/NATIVE_PERSISTENCE.md): transporte Node PostgreSQL/Redis, locks PvE por jogador, consumer, reconciliação, Grafana e gates de evidência.

[Persistência assíncrona e segurança](docs/ASYNC_PERSISTENCE.md): pool nativo, transações assíncronas, leitura concorrente com snapshot, TLS privado e evidências da cadeia de dependências.

[Observabilidade, resiliência e supply chain](docs/PRODUCTION_OBSERVABILITY.md): circuit breakers, métricas de pool, OTLP privado, SLOs, testes de indisponibilidade e entradas imutáveis de build.

[Secure Ingress & Closed Beta](docs/CLOSED_BETA.md): isolated invite-only channel, maintenance/version controls, operator CLI and private beta procedures.

[Closed Beta Qualification & Gameplay Polish](docs/BETA_QUALIFICATION.md): tutorial contextual, treino isolado, UX mobile, relatório operacional e procedimentos de privacidade.

[Premium UI Foundation](docs/PREMIUM_UI_FOUNDATION.md): shared celestial sanctuary and visual navigation roadmap.
