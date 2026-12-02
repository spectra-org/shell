//! Tokens of a launcher calculation.

#[derive(Clone, Debug, PartialEq)]
pub enum Tok {
    Num(f64),
    /// A name: a function, a constant or the `mod` operator.
    Ident(String),
    /// One of `+ - * / ^ % ! ( )`; `**`, `×`, `÷`, `−` arrive normalised.
    Op(char),
}

pub fn lex(src: &str) -> Result<Vec<Tok>, String> {
    let chars: Vec<char> = src.chars().collect();
    let mut out = Vec::new();
    let mut i = 0;
    while i < chars.len() {
        let c = chars[i];
        if c.is_whitespace() {
            i += 1;
        } else if c.is_ascii_digit()
            || (c == '.' && chars.get(i + 1).is_some_and(|d| d.is_ascii_digit()))
        {
            let (n, next) = number(&chars, i)?;
            out.push(Tok::Num(n));
            i = next;
        } else if c.is_alphabetic() {
            let start = i;
            while i < chars.len() && (chars[i].is_alphanumeric()) {
                i += 1;
            }
            let word: String = chars[start..i].iter().collect();
            let word = word.to_lowercase();
            out.push(Tok::Ident(if word == "π" { "pi".into() } else { word }));
        } else {
            let op = match c {
                '*' if chars.get(i + 1) == Some(&'*') => {
                    i += 1;
                    '^'
                }
                '×' | '·' => '*',
                '÷' => '/',
                '−' => '-',
                '√' => {
                    out.push(Tok::Ident("sqrt".into()));
                    i += 1;
                    continue;
                }
                '+' | '-' | '*' | '/' | '^' | '%' | '!' | '(' | ')' => c,
                _ => return Err(format!("unexpected '{c}'")),
            };
            out.push(Tok::Op(op));
            i += 1;
        }
    }
    Ok(out)
}

/// A number at `i`: digits (with `_` between), a fraction, an exponent.
fn number(chars: &[char], mut i: usize) -> Result<(f64, usize), String> {
    let mut text = String::new();
    let digits = |i: &mut usize, text: &mut String| {
        while *i < chars.len() && (chars[*i].is_ascii_digit() || chars[*i] == '_') {
            if chars[*i] != '_' {
                text.push(chars[*i]);
            }
            *i += 1;
        }
    };
    digits(&mut i, &mut text);
    if chars.get(i) == Some(&'.') {
        text.push('.');
        i += 1;
        digits(&mut i, &mut text);
    }
    // An exponent only when digits follow: "2e" is 2 times e.
    if matches!(chars.get(i), Some('e' | 'E')) {
        let sign = matches!(chars.get(i + 1), Some('+' | '-'));
        let at = if sign { i + 2 } else { i + 1 };
        if chars.get(at).is_some_and(|d| d.is_ascii_digit()) {
            text.push('e');
            if sign {
                text.push(chars[i + 1]);
            }
            i = at;
            digits(&mut i, &mut text);
        }
    }
    text.parse::<f64>()
        .map(|n| (n, i))
        .map_err(|_| format!("bad number {text}"))
}
