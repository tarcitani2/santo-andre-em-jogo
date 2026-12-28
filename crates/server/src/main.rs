//! `santo-andre-server`: started by the host's game (`--managed`) or by hand for testing.

use std::io::{self, BufRead, Write};
use std::path::PathBuf;
use std::process::ExitCode;
use std::thread;

use sa_gameplay::Content;
use sa_protocol::DISCOVERY_PORT;
use sa_server::config::ServerConfig;
use sa_server::discovery::Beacon;
use sa_server::net::{self, WebEndpoint};
use sa_server::room::{Entropy, Room};
use tokio::sync::oneshot;
use tracing_subscriber::EnvFilter;

const USAGE: &str = "\
Uso: santo-andre-server [opções]
  --managed            lê a configuração (uma linha JSON) da entrada padrão e
                       encerra quando ela fechar; é assim que o jogo o inicia
  --bind <ip>          endereço de escuta (padrão 127.0.0.1)
  --port <porta>       porta TCP (padrão 40240; se ocupada, usa outra livre)
  --web-port <porta>   porta HTTP/WebSocket opcional (desativada por padrão)
  --web-dir <pasta>    pasta dos arquivos estáticos da interface web
  --room-name <nome>   nome da sala
  --max-players <2-8>  lotação
A senha opcional vem da variável SANTO_ANDRE_PASSWORD.
O nível de log vem de SANTO_ANDRE_LOG (padrão info).";

fn main() -> ExitCode {
    let filter = EnvFilter::try_from_env("SANTO_ANDRE_LOG").unwrap_or_else(|_| "info".into());
    tracing_subscriber::fmt()
        .with_env_filter(filter)
        .with_writer(io::stderr)
        .with_ansi(false)
        .init();
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            tracing::error!(%error, "server stopped");
            ExitCode::FAILURE
        }
    }
}

fn run() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.iter().any(|arg| arg == "--help" || arg == "-h") {
        println!("{USAGE}");
        return Ok(());
    }
    let (config, parent) = if args == ["--managed"] {
        let (config, parent) = read_managed_config()?;
        (config, Some(parent))
    } else {
        (parse_args(&args)?, None)
    };
    let config = config.validated()?;
    let room = Room::new(config.clone(), Content::embedded()?, system_entropy()?);

    tokio::runtime::Builder::new_current_thread()
        .enable_all()
        .build()?
        .block_on(async {
            let listener = net::bind(&config).await?;
            let web_endpoint = match config.web_port {
                Some(web_port) => {
                    let web_listener = net::bind_port(config.bind, web_port).await?;
                    Some(WebEndpoint {
                        listener: web_listener,
                        dir: config.web_dir.clone(),
                    })
                }
                None => None,
            };
            let web_address = web_endpoint
                .as_ref()
                .map(|endpoint| endpoint.listener.local_addr().map(|addr| addr.to_string()))
                .transpose()?;
            announce(&listener.local_addr()?.to_string(), web_address.as_deref())?;
            let beacon = if config.dev {
                None
            } else {
                Beacon::bind(config.bind, DISCOVERY_PORT).await
            };
            net::serve_with_web(listener, web_endpoint, beacon, room, stop_signal(parent)).await;
            Ok(())
        })
}

/// Tells the parent process, on standard output, which addresses are really in use.
fn announce(address: &str, web_address: Option<&str>) -> io::Result<()> {
    let mut stdout = io::stdout().lock();
    let payload = match web_address {
        Some(web) => serde_json::json!({
            "event": "listening",
            "address": address,
            "web_address": web,
        }),
        None => serde_json::json!({ "event": "listening", "address": address }),
    };
    writeln!(stdout, "{payload}")?;
    stdout.flush()?;
    let port = |address: &str| address.rsplit(':').next().map(str::to_owned);
    tracing::info!(
        port = port(address),
        web_port = web_address.and_then(port),
        "listening"
    );
    Ok(())
}

async fn stop_signal(parent: Option<oneshot::Receiver<()>>) {
    match parent {
        // Resolves when the game closes our input, on purpose or by crashing.
        Some(parent) => {
            let _ = parent.await;
        }
        None => {
            if tokio::signal::ctrl_c().await.is_err() {
                std::future::pending::<()>().await;
            }
        }
    }
}

/// Reads the configuration line and keeps watching the pipe, so the server never outlives
/// the game that started it.
fn read_managed_config() -> Result<(ServerConfig, oneshot::Receiver<()>), String> {
    let mut line = String::new();
    io::stdin()
        .lock()
        .read_line(&mut line)
        .map_err(|error| error.to_string())?;
    // The parser's message could quote the password, so only the position is reported.
    let config = serde_json::from_str(&line)
        .map_err(|error| format!("invalid managed configuration at column {}", error.column()))?;
    let (alive, parent) = oneshot::channel();
    thread::spawn(move || {
        let _ = io::copy(&mut io::stdin().lock(), &mut io::sink());
        drop(alive);
    });
    Ok((config, parent))
}

fn parse_args(args: &[String]) -> Result<ServerConfig, String> {
    let mut config = ServerConfig {
        password: std::env::var("SANTO_ANDRE_PASSWORD").ok(),
        ..ServerConfig::default()
    };
    let mut rest = args.iter();
    while let Some(flag) = rest.next() {
        let value = rest
            .next()
            .ok_or_else(|| format!("{flag} needs a value\n{USAGE}"))?;
        let invalid = |_| format!("invalid value for {flag}: {value}");
        match flag.as_str() {
            "--bind" => config.bind = value.parse().map_err(|_| invalid(()))?,
            "--port" => config.port = value.parse().map_err(|_| invalid(()))?,
            "--web-port" => config.web_port = Some(value.parse().map_err(|_| invalid(()))?),
            "--web-dir" => config.web_dir = Some(PathBuf::from(value)),
            "--max-players" => config.max_players = value.parse().map_err(|_| invalid(()))?,
            "--room-name" => config.room_name.clone_from(value),
            _ => return Err(format!("unknown option {flag}\n{USAGE}")),
        }
    }
    Ok(config)
}

/// Seeds come from the operating system. Failing here is better than predictable tokens.
fn system_entropy() -> Result<Entropy, getrandom::Error> {
    getrandom::u64()?;
    Ok(Box::new(|| {
        loop {
            match getrandom::u64() {
                Ok(value) => return value,
                Err(error) => tracing::error!(%error, "system random source failed, retrying"),
            }
        }
    }))
}
