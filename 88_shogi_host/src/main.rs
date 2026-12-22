mod defs;
mod engine;
mod jishogi;
mod kif;
mod kifparse;
mod room;
mod room_ext;
mod shogi;
mod view;
mod web;

use std::collections::HashMap;
use std::net::SocketAddr;
use std::sync::atomic::AtomicU64;
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

pub struct App {
    pub rooms: Mutex<HashMap<String, Arc<Mutex<room::Room>>>>,
    pub next_id: AtomicU64,
    pub lan: Option<String>,
    pub public: Option<String>,
    pub develop: bool,
    pub devkit: String,
}

/// 同じ Wi-Fi の端末から見える自分のアドレス(実際には送らない UDP で、使う経路の自分のIPを聞く)
fn lan_ip() -> Option<String> {
    let s = std::net::UdpSocket::bind("0.0.0.0:0").ok()?;
    s.connect("192.0.2.1:9").ok()?;
    let ip = s.local_addr().ok()?.ip();
    (!ip.is_loopback()).then(|| ip.to_string())
}

#[tokio::main]
async fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let flag = |n: &str| args.iter().any(|a| a == n);
    let val = |n: &str| args.iter().position(|a| a == n).and_then(|i| args.get(i + 1).cloned());
    let port: u16 = val("--port").and_then(|p| p.parse().ok()).unwrap_or(defs::DEFAULT_PORT);
    let lan = flag("--lan");
    let app = Arc::new(App {
        rooms: Mutex::new(HashMap::new()),
        next_id: AtomicU64::new(1),
        lan: if lan { lan_ip().map(|ip| format!("http://{ip}:{port}")) } else { None },
        public: val("--public-url"),
        develop: flag("--develop"),
        devkit: val("--devkit").unwrap_or("../_devkit".into()),
    });

    let bind = if lan { [0, 0, 0, 0] } else { [127, 0, 0, 1] };
    let listener = match tokio::net::TcpListener::bind(SocketAddr::from((bind, port))).await {
        Ok(l) => l,
        Err(e) => {
            eprintln!("起動できません(ポート {port} は使用中?): {e}");
            std::process::exit(1);
        }
    };
    println!("♟  将棋ホスト 起動");
    println!("  あなた(ホスト): http://localhost:{port}");
    if let Some(u) = &app.lan {
        println!("  同じ Wi-Fi の友人: {u}  (対局を作ると、招待 URL が出ます)");
    }
    if let Some(u) = &app.public {
        println!("  外から入る友人: {u}");
    }
    if app.develop {
        println!("  開発モード: 操作の記録は feedback/ に保存");
    }
    if flag("--open") {
        let _ = std::process::Command::new("open").arg(format!("http://localhost:{port}")).spawn();
    }

    let ticker = app.clone();
    tokio::spawn(async move {
        let mut n = 0u32;
        loop {
            tokio::time::sleep(Duration::from_millis(250)).await;
            let now = Instant::now();
            let rooms: Vec<_> = ticker.rooms.lock().unwrap().values().cloned().collect();
            for r in rooms {
                r.lock().unwrap().tick(now);
            }
            n += 1;
            if n % 240 == 0 {
                // 誰もつないでいない部屋は一定時間で片づける
                ticker.rooms.lock().unwrap().retain(|_, r| !r.lock().unwrap().is_idle(now, defs::ROOM_IDLE_SECS));
            }
        }
    });

    let router = web::routes(app);
    axum::serve(listener, router.into_make_service_with_connect_info::<SocketAddr>()).await.unwrap();
}
