//! `Raw<T>`: an entry kept as read, with `T`'s schema. Parsed later, one
//! entry at a time, so a bad one is a warning (094) and presets can be
//! changed key by key.

use std::marker::PhantomData;

use serde::{Deserialize, Serialize};
use serde_json::Value;

#[derive(Clone, Debug, PartialEq)]
pub struct Raw<T> {
    pub value: Value,
    _t: PhantomData<T>,
}

impl<T> Raw<T> {
    pub fn new(value: Value) -> Self {
        Raw {
            value,
            _t: PhantomData,
        }
    }
}

impl<'de, T> Deserialize<'de> for Raw<T> {
    fn deserialize<D: serde::Deserializer<'de>>(d: D) -> Result<Self, D::Error> {
        Ok(Raw::new(Value::deserialize(d)?))
    }
}

impl<T> Serialize for Raw<T> {
    fn serialize<S: serde::Serializer>(&self, s: S) -> Result<S::Ok, S::Error> {
        self.value.serialize(s)
    }
}

impl<T: schemars::JsonSchema> schemars::JsonSchema for Raw<T> {
    fn schema_name() -> std::borrow::Cow<'static, str> {
        T::schema_name()
    }

    fn schema_id() -> std::borrow::Cow<'static, str> {
        T::schema_id()
    }

    fn json_schema(g: &mut schemars::SchemaGenerator) -> schemars::Schema {
        T::json_schema(g)
    }
}
