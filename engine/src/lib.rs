//! TS 825 / TS 2164 ısı kaybı ve tesisat hesap motoru.
//!
//! Tek doğruluk kaynağı: bu crate hem API (JSON) hem de FFI/WASM istemcileri
//! tarafından kullanılır. Tüm hesaplar `f64` ve SI türevi birimlerle yapılır.
//!
//! Kapsam:
//! - M1 ısı kaybı (TS 2164): katmanlı K/U, mahal kaybı, sızıntı, ZD/ZW/ZH
//! - M2 radyatör (EN 442 + BOM, >2000 mm bölme)
//! - M3 kazan/kombi kapasitesi
//! - M4 boru çapı ve hız
//! - M5 Darcy-Weisbach basınç kaybı ve pompa
//! - M6 yerden ısıtma (TS EN 1264), ısı pompası, doğalgaz (<=50 mbar)

pub mod boiler;
pub mod constants;
pub mod data;
pub mod error;
pub mod extra_tools;
pub mod ffi;
pub mod heat_loss;
pub mod pipe_sizing;
pub mod pressure_pump;
pub mod radiator;
pub mod tools;

pub use boiler::{size_boiler, BoilerInput, BoilerOutput};
pub use constants::DISCLAIMER;
pub use error::{EngineError, EngineResult};
pub use extra_tools::{
    heat_pump, natural_gas, ufh, HeatPumpInput, HeatPumpOutput, NaturalGasInput, NaturalGasOutput,
    UfhInput, UfhOutput,
};
pub use heat_loss::{overall_k, room_heat_loss, Layer, RoomHeatLossInput, RoomHeatLossOutput};
pub use pipe_sizing::{select_pipe, PipeInput, PipeOutput};
pub use pressure_pump::{
    darcy_weisbach, pump_selection, DarcyInput, DarcyOutput, PumpInput, PumpOutput,
};
pub use radiator::{size_radiator, RadiatorInput, RadiatorOutput};
pub use tools::{calculate_project, run_tool, u_value};
