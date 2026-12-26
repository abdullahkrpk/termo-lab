fn main() {
    println!("cargo:rerun-if-changed=../../data/isi_kaybi_verileri.json");
    println!("cargo:rerun-if-changed=../../data/ek2_dogrulama_raporu.json");
}
