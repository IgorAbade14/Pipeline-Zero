# 🚀 Pipeline-Zero

Pipeline de entrega ponta a ponta na AWS: uma API em FastAPI empacotada em Docker, validada por CI a cada pull request e publicada automaticamente no Amazon ECR a cada merge, com a infraestrutura inteira descrita em Terraform.

Projeto de portfólio que reúne o que sei fazer como DevOps na nuvem: infraestrutura como código, CI/CD sem chaves fixas, containers e controle de custos.

## 💡 Por que este projeto existe

Fiz o Pipeline-Zero para consolidar o que aprendi em um programa de formação em AWS, no qual fui aprovado e conquistei o badge. Comecei a planejá-lo pouco depois de iniciar esses estudos, e já fazia um tempo que eu sentia falta de praticar de verdade o que estava aprendendo.

A ideia era sair da teoria e montar, do começo ao fim, o caminho que um código percorre até rodar na nuvem: infraestrutura descrita em código, validação automática a cada mudança, publicação da imagem, serviço em contêiner por trás de um balanceador de carga e controle de custos. É a área de DevOps em nuvem, que é a carreira que eu quero seguir, num só repositório.

**Como foi construído:** o planejamento teve apoio de IA, e o código (Terraform, workflows, aplicação) eu escrevi, testei e depurei. Os problemas que apareceram pelo caminho estão documentados abaixo, porque foi ali que mais aprendi.

**O que este projeto mostra:** o que eu sei fazer como DevOps em nuvem hoje. A partir dele, o próximo passo é aplicar essa base num projeto que nasça de uma necessidade minha, do planejamento à entrega.

## 🏗️ Arquitetura

```mermaid
flowchart LR
    Dev[Desenvolvedor] -->|pull request| CI[GitHub Actions: CI]
    CI -->|testes, build, terraform validate, Checkov| PR{Checks verdes?}
    PR -->|merge na main| Deploy[GitHub Actions: Deploy]
    Deploy -->|OIDC, sem chaves fixas| AWS[(AWS)]
    Deploy -->|docker push, tag = commit| ECR[Amazon ECR]
    Deploy -->|atualiza se existir| ECS

    subgraph AWS_VPC[VPC, 2 AZs]
        ALB[Application Load Balancer] --> ECS[ECS Fargate: API FastAPI]
    end

    ECR -.imagem.-> ECS
    Usuario[Usuario] -->|HTTP :80| ALB
    ECS -.logs.-> CW[CloudWatch Logs]
```

## 📦 O que tem aqui
- 🐍 **API** (`app/`): FastAPI com `/health` e `/version`, container sem usuário root.
- ☁️ **Infraestrutura** (`terraform/`): VPC, subnets em duas zonas, Security Groups, ECR, ALB, cluster e serviço ECS Fargate, CloudWatch Logs, papéis IAM. Estado remoto no S3 com bloqueio de estado.
- ✅ **CI** (`.github/workflows/ci.yml`): a cada pull request roda testes (pytest), build do Docker, `terraform fmt` e `validate`, e análise de segurança com Checkov.
- 🚢 **Deploy** (`.github/workflows/deploy.yml`): a cada merge na `main` constrói a imagem, envia ao ECR com o hash do commit como tag e, se o serviço ECS estiver ativo, registra uma nova versão da task definition e atualiza o serviço (com rollback automático pelo circuit breaker).

## 🧠 Decisões de projeto
- 🔑 **OIDC em vez de chaves de acesso:** o GitHub Actions assume um papel na AWS com credenciais temporárias, sem segredos guardados no repositório.
- 🛡️ **Privilégio mínimo:** o papel do pipeline só pode enviar imagens ao nosso repositório ECR e atualizar o nosso serviço ECS.
- 🏷️ **Tags de imagem imutáveis, com o hash do commit:** cada imagem é rastreável até um commit, e o pipeline pula o envio se a imagem já existe.
- 🔒 **Security Group do container só aceita o do ALB:** a API não fica exposta diretamente.
- 💸 **Controle de custo:** o ALB e o serviço ECS ficam atrás da variável `app_enabled` (padrão `false`) e só existem quando eu ligo para testar. Há um alerta no AWS Budgets.

## ▶️ Como rodar
```bash
cd terraform
terraform init
terraform plan -out=tfplan
terraform apply tfplan                       # cria a base (sem ALB nem serviço)
terraform apply -var="app_enabled=true"      # liga o ALB e o serviço (gera custo)
terraform apply                              # desliga de novo
```
Requer AWS CLI configurada e Terraform 1.10 ou mais novo. A variável `AWS_ROLE_ARN` precisa estar configurada nas variáveis do repositório no GitHub.

## 📸 Evidências
![Documentação da API pelo ALB](docs/img/01-docs.png)
![Target group saudável](docs/img/02-target-group.png)
![Serviço ECS com a task em execução](docs/img/03-ecs-service.png)
![Logs no CloudWatch](docs/img/04-logs.png)

## 🐛 Problemas que encontrei e como resolvi

**1. OIDC negando o acesso (`sts:AssumeRoleWithWebIdentity`)**
- Sintoma: o workflow não conseguia assumir o papel na AWS.
- Causa: a condição `sub` da política de confiança usava o formato antigo, e o GitHub passou a incluir os IDs numéricos do dono e do repositório.
- Solução: um passo de diagnóstico imprimiu as claims reais e a condição foi atualizada para o formato com IDs.

**2. Container não ficaria saudável no ALB** *(pego na revisão, antes do apply)*
- Sintoma esperado: target `unhealthy` com a aplicação rodando.
- Causa: o Security Group do container liberava a porta 8080, mas a API escuta na 8000.
- Solução: porta corrigida para 8000 no Security Group.

**3. Target group com tipo errado para Fargate** *(pego na revisão)*
- Sintoma esperado: o serviço ECS não conseguiria se registrar no target group.
- Causa: `target_type = "instance"`, mas no Fargate com `awsvpc` cada container tem seu próprio IP.
- Solução: `target_type = "ip"`.

**4. Task sem acesso ao ECR** *(pego na revisão)*
- Sintoma esperado: `CannotPullContainerError` por timeout.
- Causa: `assign_public_ip = false` em subnets públicas e sem NAT Gateway, então a task não tinha rota para a internet.
- Solução: `assign_public_ip = true`, com o Security Group aceitando tráfego só do ALB.

**5. Push da imagem com 403 no pipeline**
- Sintoma: o build passava, as camadas eram enviadas, e o push falhava com `403 Forbidden` na consulta do manifest.
- Causa: faltava `ecr:BatchGetImage` na política de privilégio mínimo do papel do pipeline.
- Solução: ação adicionada à política, restrita ao repositório ECR do projeto. O build também passou a usar `--provenance=false` para enviar uma imagem simples.

**6. Terraform brigando com o pipeline** *(antecipado no projeto)*
- Sintoma esperado: um `terraform apply` voltaria o serviço para a versão da task definition do Terraform, desfazendo o último deploy.
- Causa: o pipeline registra novas versões da task definition fora do Terraform.
- Solução: `ignore_changes = [task_definition]` no serviço, além do rollback automático (circuit breaker).

## 🔭 Limitações e próximos passos
- O caminho de atualização do serviço ECS no deploy foi validado com o serviço desligado (o job pula). Falta um teste com o app ligado.
- HTTPS no ALB (hoje só HTTP, porta 80).
- Subnets privadas com NAT Gateway para as tasks (mais seguro, mais caro).
- Alarmes no CloudWatch além dos logs.
- Rodar o Checkov também nos arquivos Terraform.
- Papel de tarefa do container com privilégio mínimo.