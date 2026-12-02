//! The launcher's calculator: a small offline evaluator. No units,
//! no currencies, no network (qalc would fetch exchange rates). Numbers,
//! the operators `+ − × ÷ ^ mod`, `%` (percent), `!` (factorial),
//! brackets, implicit multiplication, pi/tau/e and a few functions.

mod lexer;
mod parser;
#[cfg(test)]
mod tests;

/// Longest input evaluated; longer is refused.
const MAX_LEN: usize = 256;

/// The reply for the shell: `value` when the input is arithmetic, `error`
/// only when the user asked for a result ("=").
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Answer {
    pub value: Option<String>,
    pub error: Option<String>,
}

pub fn eval(expr: &str) -> Result<f64, String> {
    Ok(run(expr)?.0)
}

/// The input is a calculation, not a bare value or a word: it parses and
/// has an operator, a function call or an implicit product.
pub fn looks_like_math(expr: &str) -> bool {
    matches!(run(expr), Ok((_, ops)) if ops > 0)
}

pub fn answer(expr: &str, force: bool) -> Answer {
    if expr.chars().count() > MAX_LEN {
        return if force {
            Answer {
                value: None,
                error: Some("too long".into()),
            }
        } else {
            Answer::default()
        };
    }
    match run(expr) {
        Ok((v, ops)) if force || ops > 0 => Answer {
            value: Some(format(v)),
            error: None,
        },
        Err(e) if force => Answer {
            value: None,
            error: Some(e),
        },
        _ => Answer::default(),
    }
}

fn run(expr: &str) -> Result<(f64, u32), String> {
    if expr.chars().count() > MAX_LEN {
        return Err("too long".into());
    }
    let toks = lexer::lex(expr)?;
    let mut p = parser::Parser::new(toks);
    let v = p.parse()?;
    if !v.is_finite() {
        return Err("no finite result".into());
    }
    Ok((v, p.ops))
}

/// Plain text, ready to copy: up to 10 decimals with the zeros trimmed,
/// scientific from 1e15 up and under 1e-6.
pub fn format(x: f64) -> String {
    let x = if x == 0.0 { 0.0 } else { x };
    let a = x.abs();
    if a != 0.0 && !(1e-6..1e15).contains(&a) {
        let s = format!("{x:.9e}");
        let (mant, exp) = s.split_once('e').unwrap_or((&s, "0"));
        return format!("{}e{exp}", trim(mant));
    }
    trim(&format!("{x:.10}")).to_string()
}

fn trim(s: &str) -> &str {
    if s.contains('.') {
        s.trim_end_matches('0').trim_end_matches('.')
    } else {
        s
    }
}
