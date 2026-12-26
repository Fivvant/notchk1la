fn main() {
    let obj = format!("{}/panel.o", std::env::var("OUT_DIR").unwrap());
    assert!(std::process::Command::new("clang")
        .args(["-Os", "-fobjc-arc", "-c", "panel.m", "-o", &obj])
        .status()
        .unwrap()
        .success());
    println!("cargo:rerun-if-changed=panel.m");
    println!("cargo:rerun-if-changed=Preview.h");
    println!("cargo:rustc-link-arg={obj}");
    println!("cargo:rustc-link-lib=framework=AppKit");
    println!("cargo:rustc-link-lib=framework=ApplicationServices");
    println!("cargo:rustc-link-lib=framework=Foundation");
    println!("cargo:rustc-link-lib=framework=ServiceManagement");
}
