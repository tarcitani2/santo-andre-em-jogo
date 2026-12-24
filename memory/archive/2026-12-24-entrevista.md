# Memória operacional · Santo André em jogo

**Estado em 24/12/2026** — entrevista de 40 decisões concluída. Design v0.2 em Santo-Andre-GDD.markdown. Este arquivo pode iniciar memory/CURRENT.md. Não há protótipo, build, instalador ou testes de jogo nesta entrega.

**Próxima tarefa sugerida** — validar Godot 4 + GDExtension Rust no Windows e um servidor Rust iniciado pela interface. Dois PCs na mesma rede virtual devem entrar por IP e porta sem depender da descoberta. Registrar versões e resultado real. Depois testar oferta pública com três amigos.

**Decisões essenciais**

- Windows, instalador, gratuito, código aberto. Godot para cena 3D low poly e Rust para regras e servidor.
- 2 a 6 amigos, 40 casas, 8 bairros, 24 ruas, 4 companhias. Câmera automática.
- Negociação pública com 10 segundos de intervenção. Saldo e cartas privados.
- Hospedagem no computador do anfitrião. Rede virtual externa. Sem salvamento. Pausa de 60 s, piloto conservador e votação após 5 min.
- Pesquisa original em Banco-Imobiliario-Regras-e-Fluxos.markdown. A Parte II antiga foi substituída pelo GDD v0.2.

**Pendências** — fornecedor da rede, garantias antes da falência, remoção, regras de turno, prazos, preços e lista final de ruas. Não assumir que sugestões do GDD foram aprovadas.

**Ao concluir uma tarefa** — conferir o código, substituir estado e próxima ação, registrar testes executados e falhas reais. Evitar repetir o GDD. Não guardar segredos nem dados de sessão.
