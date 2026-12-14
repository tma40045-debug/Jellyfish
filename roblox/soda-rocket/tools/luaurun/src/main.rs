// Luau の構文チェック（--check ファイル...）と、スクリプトの実行（ファイル1つ）をする小さな道具。
use mlua::{Lua, Result};
use std::{env, fs, process};

fn main() -> Result<()> {
    let args: Vec<String> = env::args().skip(1).collect();
    let lua = Lua::new();
    if args.first().map(|s| s.as_str()) == Some("--check") {
        let mut failed = false;
        for path in &args[1..] {
            let src = fs::read_to_string(path).expect("read");
            match lua.load(&src).set_name(path.as_str()).into_function() {
                Ok(_) => println!("OK   {path}"),
                Err(e) => { println!("FAIL {path}: {e}"); failed = true; }
            }
        }
        if failed { process::exit(1); }
        return Ok(());
    }
    let path = &args[0];
    // テストから使う道具：ファイルを読む readfile と、文字列をコンパイルする compile
    let readfile = lua.create_function(|_, p: String| Ok(fs::read_to_string(p).map_err(mlua::Error::external)?))?;
    lua.globals().set("readfile", readfile)?;
    let compile = lua.create_function(|l, (src, name): (String, String)| l.load(&src).set_name(name).into_function())?;
    lua.globals().set("compile", compile)?;
    let src = fs::read_to_string(path).expect("read");
    if let Err(e) = lua.load(&src).set_name(path.as_str()).exec() {
        eprintln!("{e}");
        process::exit(1);
    }
    Ok(())
}
