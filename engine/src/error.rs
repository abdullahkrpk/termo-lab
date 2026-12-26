//! Hata tipi: API 422 karşılığı ve doğrulama kodları.

use serde::Serialize;
use std::fmt;

#[derive(Debug, Clone, Serialize)]
pub struct EngineError {
    pub error_code: String,
    pub message: String,
    #[serde(skip)]
    pub http_status: u16,
}

impl EngineError {
    pub fn new(code: &str, message: impl Into<String>) -> Self {
        Self {
            error_code: code.to_string(),
            message: message.into(),
            http_status: 422,
        }
    }

    pub fn invalid(message: impl Into<String>) -> Self {
        Self::new("ENGINE_ERROR", message)
    }

    pub fn invalid_net_area(message: impl Into<String>) -> Self {
        Self::new("INVALID_NET_AREA", message)
    }

    pub fn non_finite(field: &str) -> Self {
        Self::new(
            "NON_FINITE_INPUT",
            format!("{field} sonlu bir sayi olmalidir; NaN veya sonsuz (Inf) kabul edilmez."),
        )
    }

    pub fn payload_too_large(limit: usize) -> Self {
        let mut error = Self::new(
            "PAYLOAD_TOO_LARGE",
            format!("Girdi govdesi {limit} bayt sinirini asiyor."),
        );
        error.http_status = 413;
        error
    }
}

/// Bir `f64` girdinin sonlu oldugunu dogrular (NaN/Inf -> `NON_FINITE_INPUT`).
pub fn ensure_finite(value: f64, field: &str) -> EngineResult<f64> {
    if value.is_finite() {
        Ok(value)
    } else {
        Err(EngineError::non_finite(field))
    }
}

/// 256 KB C ABI / API govde siniri.
pub const MAX_PAYLOAD_BYTES: usize = 256 * 1024;

impl fmt::Display for EngineError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}: {}", self.error_code, self.message)
    }
}

impl std::error::Error for EngineError {}

pub type EngineResult<T> = Result<T, EngineError>;
