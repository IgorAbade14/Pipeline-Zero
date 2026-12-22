# Pipeline-Zero

Pipeline de entrega ponta a ponta na AWS: uma API em FastAPI empacotada em Docker, validada por CI a cada pull request e publicada automaticamente no Amazon ECR a cada merge, com a infraestrutura inteira descrita em Terraform.

Projeto de portfólio que reúne o que sei fazer como DevOps na nuvem: infraestrutura como código, CI/CD sem chaves fixas, containers e controle de custos.

## Arquitetura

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

## O que tem aqui
- **API** (`app/`): FastAPI com `/health` e `/version`, container sem usuário root.
- **Infraestrutura** (`terraform/`): VPC, subnets em duas zonas, Security Groups, ECR, ALB, cluster e serviço ECS Fargate, CloudWatch Logs, papéis IAM. Estado remoto no S3 com bloqueio de estado.
- **CI** (`.github/workflows/ci.yml`): a cada pull request roda testes (pytest), build do Docker, `terraform fmt` e `validate`, e análise de segurança com Checkov.
- **Deploy** (`.github/workflows/deploy.yml`): a cada merge na `main` constrói a imagem, envia ao ECR com o hash do commit como tag e, se o serviço ECS estiver ativo, registra uma nova versão da task definition e atualiza o serviço (com rollback automático pelo circuit breaker).

## Decisões de projeto
- **OIDC em vez de chaves de acesso:** o GitHub Actions assume um papel na AWS com credenciais temporárias, sem segredos guardados no repositório.
- **Privilégio mínimo:** o papel do pipeline só pode enviar imagens ao nosso repositório ECR e atualizar o nosso serviço ECS.
- **Tags de imagem imutáveis, com o hash do commit:** cada imagem é rastreável até um commit, e o pipeline pula o envio se a imagem já existe.
- **Security Group do container só aceita o do ALB:** a API não fica exposta diretamente.
- **Controle de custo:** o ALB e o serviço ECS ficam atrás da variável `app_enabled` (padrão `false`) e só existem quando eu ligo para testar. Há um alerta no AWS Budgets.

## Como rodar
```bash
cd terraform
terraform init
terraform plan -out=tfplan
terraform apply tfplan                       # cria a base (sem ALB nem serviço)
terraform apply -var="app_enabled=true"      # liga o ALB e o serviço (gera custo)
terraform apply                              # desliga de novo
```
Requer AWS CLI configurada e Terraform 1.10 ou mais novo. A variável `AWS_ROLE_ARN` precisa estar configurada nas variáveis do repositório no GitHub.

## Evidências
![Documentação da API pelo ALB](docs/img/01-docs.png)
![Target group saudável](docs/img/02-target-group.png)
![Serviço ECS com a task em execução](docs/img/03-ecs-service.png)
![Logs no CloudWatch](docs/img/04-logs.png)

## Problemas que encontrei e como resolvi
*(escreva 1 ou 2 frases em cada item, com as suas palavras: o que aconteceu e o que resolveu)*

- **OIDC: "Not authorized to perform sts:AssumeRoleWithWebIdentity".** *(dica: o `sub` precisava do formato com IDs numéricos do dono e do repositório)*
- **Container não ficava saudável no ALB.** *(dica: a porta do Security Group estava errada, 8080 em vez de 8000)*
- **Target group com tipo errado para Fargate.** *(dica: `instance` não funciona com `awsvpc`, precisa ser `ip`)*
- **Task sem acesso ao ECR.** *(dica: sem IP público e sem NAT, a task não alcança a internet)*
- **Push da imagem com 403 no pipeline.** *(dica: faltava `ecr:BatchGetImage` na política do papel)*
- **Terraform brigando com o pipeline.** *(dica: `ignore_changes` na task definition do serviço)*

## Limitações e próximos passos
- O caminho de atualização do serviço ECS no deploy foi validado com o serviço desligado (o job pula). Falta um teste com o app ligado.
- HTTPS no ALB (hoje só HTTP, porta 80).
- Subnets privadas com NAT Gateway para as tasks (mais seguro, mais caro).
- Alarmes no CloudWatch além dos logs.
- Rodar o Checkov também nos arquivos Terraform.
- Papel de tarefa do container com privilégio mínimo.