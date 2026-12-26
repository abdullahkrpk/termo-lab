//! C ABI koprusu (Flutter `dart:ffi` ve diger yerel istemciler icin).
//!
//! Sozlesme: UTF-8 JSON alir, UTF-8 JSON doner. Donen isaretci
//! [`isi_kaybi_free_string`] ile serbest birakilmalidir.
//!
//! Guvenlik (F-01..F-10):
//! - Her giris noktasi `catch_unwind` ile sarilir; panic disari sizmaz.
//! - Govde 256 KB ile sinirlidir (`PAYLOAD_TOO_LARGE`, HTTP 413).
//! - Hata kodlari (`INVALID_NET_AREA`, `UNKNOWN_TOOL`, `FLAGGED_SETTLEMENT`, ...)
//!   oldugu gibi korunur.

use crate::error::{EngineError, EngineResult, MAX_PAYLOAD_BYTES};
use crate::{calculate_project, data, run_tool, u_value};
use serde_json::Value;
use std::ffi::{c_char, CStr, CString};
use std::panic::{catch_unwind, AssertUnwindSafe};

fn to_c_string(value: String) -> *mut c_char {
    match CString::new(value) {
        Ok(text) => text.into_raw(),
        Err(_) => std::ptr::null_mut(),
    }
}

fn error_json(error: EngineError) -> String {
    serde_json::json!({
        "ok": false,
        "error": {
            "error_code": error.error_code,
            "message": error.message,
            "http_status": error.http_status,
        }
    })
    .to_string()
}

/// Panic ve normal hatalari tek bicimde JSON'a cevirir.
fn guard<F: FnOnce() -> EngineResult<Value>>(body: F) -> *mut c_char {
    let payload = match catch_unwind(AssertUnwindSafe(body)) {
        Ok(Ok(value)) => serde_json::json!({ "ok": true, "data": value }).to_string(),
        Ok(Err(error)) => error_json(error),
        Err(_) => error_json(EngineError::new(
            "ENGINE_PANIC",
            "Hesap motorunda beklenmeyen bir ic hata olustu.",
        )),
    };
    to_c_string(payload)
}

unsafe fn read_input(input: *const c_char) -> EngineResult<String> {
    if input.is_null() {
        return Err(EngineError::invalid("Girdi bos olamaz"));
    }
    let text = CStr::from_ptr(input)
        .to_str()
        .map(str::to_string)
        .map_err(|_| EngineError::invalid("Girdi UTF-8 degil"))?;
    if text.len() > MAX_PAYLOAD_BYTES {
        return Err(EngineError::payload_too_large(MAX_PAYLOAD_BYTES));
    }
    Ok(text)
}

fn parse_json(text: &str) -> EngineResult<Value> {
    serde_json::from_str(text).map_err(|e| EngineError::invalid(format!("Gecersiz JSON: {e}")))
}

/// Proje hesabi: M1 -> M2 -> M3.
///
/// # Safety
/// `payload_json` gecerli, NUL ile sonlanmis bir UTF-8 dizge olmalidir.
#[no_mangle]
pub unsafe extern "C" fn isi_kaybi_calculate_project_json(
    payload_json: *const c_char,
) -> *mut c_char {
    guard(|| {
        let text = read_input(payload_json)?;
        let value = parse_json(&text)?;
        calculate_project(&value)
    })
}

/// Hizli arac: `tool_id` + JSON govde.
///
/// # Safety
/// Her iki isaretci de gecerli, NUL ile sonlanmis UTF-8 dizge olmalidir.
#[no_mangle]
pub unsafe extern "C" fn isi_kaybi_run_tool_json(
    tool_id: *const c_char,
    payload_json: *const c_char,
) -> *mut c_char {
    guard(|| {
        let id = read_input(tool_id)?;
        let text = read_input(payload_json)?;
        let value = parse_json(&text)?;
        run_tool(&id, &value)
    })
}

/// 548 yerlesim + 4 supheli ilce bayragi (istemci secicisi icin).
#[no_mangle]
pub extern "C" fn isi_kaybi_reference_json() -> *mut c_char {
    let payload = catch_unwind(AssertUnwindSafe(|| {
        let settlements: Vec<Value> = data::settlements()
            .iter()
            .filter_map(|item| item.get("name").and_then(Value::as_str))
            .filter_map(data::settlement)
            .map(|settlement| serde_json::to_value(settlement).unwrap_or(Value::Null))
            .collect();
        serde_json::json!({
            "ok": true,
            "data": {
                "settlements": settlements,
                "materials": data::materials(),
                "material_count": data::materials().len(),
                "disclaimer": crate::DISCLAIMER,
                "max_payload_bytes": MAX_PAYLOAD_BYTES,
            }
        })
        .to_string()
    }))
    .unwrap_or_else(|_| {
        error_json(EngineError::new(
            "ENGINE_PANIC",
            "Referans verisi okunamadi.",
        ))
    });
    to_c_string(payload)
}

/// Katmanli yapi elemani K/U hesabi.
///
/// # Safety
/// `payload_json` gecerli, NUL ile sonlanmis bir UTF-8 dizge olmalidir.
#[no_mangle]
pub unsafe extern "C" fn isi_kaybi_u_value_json(payload_json: *const c_char) -> *mut c_char {
    guard(|| {
        let text = read_input(payload_json)?;
        let value = parse_json(&text)?;
        u_value(&value)
    })
}

/// [`isi_kaybi_calculate_project_json`] ve benzerlerinin dondurdugu dizgeyi serbest birakir.
///
/// # Safety
/// Isaretci bu kutuhanenin dondurdugu bir isaretci olmali ve yalnizca bir kez
/// serbest birakilmalidir.
#[no_mangle]
pub unsafe extern "C" fn isi_kaybi_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        drop(CString::from_raw(ptr));
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    unsafe fn call(text: &str) -> Value {
        let payload = CString::new(text).unwrap();
        let out = isi_kaybi_calculate_project_json(payload.as_ptr());
        assert!(!out.is_null());
        let body = CStr::from_ptr(out).to_str().unwrap().to_string();
        isi_kaybi_free_string(out);
        serde_json::from_str(&body).unwrap()
    }

    #[test]
    fn ffi_project_roundtrip_returns_json() {
        let value = unsafe { call(r#"{"settlementName":"ANKARA","rooms":[]}"#) };
        assert_eq!(value["ok"], true);
        assert!(value["data"]["disclaimer"].as_str().is_some());
    }

    #[test]
    fn ffi_invalid_json_returns_structured_error() {
        let value = unsafe { call("{") };
        assert_eq!(value["ok"], false);
        assert_eq!(value["error"]["http_status"], 422);
    }

    #[test]
    fn ffi_rejects_payload_over_256kb() {
        let huge = format!(
            r#"{{"settlementName":"{}"}}"#,
            "A".repeat(MAX_PAYLOAD_BYTES)
        );
        let value = unsafe { call(&huge) };
        assert_eq!(value["ok"], false);
        assert_eq!(value["error"]["error_code"], "PAYLOAD_TOO_LARGE");
        assert_eq!(value["error"]["http_status"], 413);
    }

    #[test]
    fn ffi_run_tool_preserves_error_code() {
        unsafe {
            let tool = CString::new("bilinmeyen").unwrap();
            let payload = CString::new("{}").unwrap();
            let out = isi_kaybi_run_tool_json(tool.as_ptr(), payload.as_ptr());
            let body = CStr::from_ptr(out).to_str().unwrap().to_string();
            isi_kaybi_free_string(out);
            let value: Value = serde_json::from_str(&body).unwrap();
            assert_eq!(value["error"]["error_code"], "UNKNOWN_TOOL");
        }
    }

    #[test]
    fn ffi_reference_lists_all_settlements() {
        unsafe {
            let out = isi_kaybi_reference_json();
            let text = CStr::from_ptr(out).to_str().unwrap().to_string();
            isi_kaybi_free_string(out);
            let value: Value = serde_json::from_str(&text).unwrap();
            assert_eq!(value["data"]["settlements"].as_array().unwrap().len(), 548);
        }
    }

    #[test]
    fn ffi_guard_converts_panic_to_structured_error() {
        let out = guard(|| panic!("kasitli test panigi"));
        assert!(!out.is_null());
        let body = unsafe { CStr::from_ptr(out).to_str().unwrap().to_string() };
        unsafe { isi_kaybi_free_string(out) };
        let value: Value = serde_json::from_str(&body).unwrap();
        assert_eq!(value["ok"], false);
        assert_eq!(value["error"]["error_code"], "ENGINE_PANIC");
        assert_eq!(value["error"]["http_status"], 422);
    }
}
