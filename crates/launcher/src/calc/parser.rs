//! Recursive descent over the tokens. Grammar, loosest first:
//!   expr    = term (("+" | "-") term)*
//!   term    = unary (("*" | "/" | "mod") unary | <implicit *> power)*
//!   unary   = ("-" | "+") unary | power
//!   power   = postfix ("^" unary)?          (right-associative)
//!   postfix = primary ("%" | "!")*
//!   primary = number | "(" expr ")" | name "(" expr ")" | constant
//! Implicit multiplication: a factor followed by "(" or a name ("2pi",
//! "2(3+1)"). Percent as calculators do it: a term that is only "y%" after
//! "+" or "-" is a share of what came before (100+10% = 110, 100-10% = 90);
//! elsewhere y% is y/100 (200*15% = 30). `ops` counts what makes the input arithmetic rather than a
//! bare value (an operator, a function call, an implicit product).

use super::lexer::Tok;

const MAX_DEPTH: u32 = 64;

pub struct Parser {
    toks: Vec<Tok>,
    at: usize,
    depth: u32,
    pub ops: u32,
    /// The factor just parsed ended in "%" (see `term`).
    pct: bool,
}

impl Parser {
    pub fn new(toks: Vec<Tok>) -> Self {
        Self {
            toks,
            at: 0,
            depth: 0,
            ops: 0,
            pct: false,
        }
    }

    pub fn parse(&mut self) -> Result<f64, String> {
        if self.toks.is_empty() {
            return Err("type an expression".into());
        }
        let v = self.expr()?;
        match self.peek() {
            None => Ok(v),
            Some(t) => Err(format!("unexpected {}", show(t))),
        }
    }

    fn peek(&self) -> Option<&Tok> {
        self.toks.get(self.at)
    }

    fn next(&mut self) -> Option<Tok> {
        let t = self.toks.get(self.at).cloned();
        self.at += 1;
        t
    }

    fn eat(&mut self, c: char) -> bool {
        if self.peek() == Some(&Tok::Op(c)) {
            self.at += 1;
            true
        } else {
            false
        }
    }

    fn deeper(&mut self) -> Result<(), String> {
        self.depth += 1;
        if self.depth > MAX_DEPTH {
            return Err("too deeply nested".into());
        }
        Ok(())
    }

    fn expr(&mut self) -> Result<f64, String> {
        self.deeper()?;
        let mut v = self.term()?.0;
        loop {
            if self.eat('+') {
                self.ops += 1;
                let (t, pct) = self.term()?;
                v = if pct { v * (1.0 + t) } else { v + t };
            } else if self.eat('-') {
                self.ops += 1;
                let (t, pct) = self.term()?;
                v = if pct { v * (1.0 - t) } else { v - t };
            } else {
                break;
            }
        }
        self.depth -= 1;
        Ok(v)
    }

    /// The value and whether the term is a lone percentage ("10%").
    fn term(&mut self) -> Result<(f64, bool), String> {
        let mut v = self.unary()?;
        let mut pct = self.pct;
        loop {
            pct = pct
                && !matches!(
                    self.peek(),
                    Some(Tok::Op('*' | '/' | '(')) | Some(Tok::Ident(_))
                );
            match self.peek() {
                Some(Tok::Op('*')) => {
                    self.at += 1;
                    self.ops += 1;
                    v *= self.unary()?;
                }
                Some(Tok::Op('/')) => {
                    self.at += 1;
                    self.ops += 1;
                    let d = self.unary()?;
                    if d == 0.0 {
                        return Err("division by zero".into());
                    }
                    v /= d;
                }
                Some(Tok::Ident(w)) if w == "mod" => {
                    self.at += 1;
                    self.ops += 1;
                    let d = self.unary()?;
                    if d == 0.0 {
                        return Err("division by zero".into());
                    }
                    v = v.rem_euclid(d);
                }
                Some(Tok::Op('(')) | Some(Tok::Ident(_)) => {
                    self.ops += 1;
                    v *= self.power()?;
                }
                _ => break,
            }
        }
        Ok((v, pct))
    }

    fn unary(&mut self) -> Result<f64, String> {
        if self.eat('-') {
            self.ops += 1;
            self.deeper()?;
            let v = -self.unary()?;
            self.depth -= 1;
            return Ok(v);
        }
        if self.eat('+') {
            self.deeper()?;
            let v = self.unary()?;
            self.depth -= 1;
            return Ok(v);
        }
        self.power()
    }

    fn power(&mut self) -> Result<f64, String> {
        let base = self.postfix()?;
        if self.eat('^') {
            self.ops += 1;
            self.deeper()?;
            let exp = self.unary()?;
            self.depth -= 1;
            self.pct = false;
            return Ok(base.powf(exp));
        }
        Ok(base)
    }

    fn postfix(&mut self) -> Result<f64, String> {
        let mut v = self.primary()?;
        self.pct = false;
        loop {
            if self.eat('%') {
                self.ops += 1;
                self.pct = true;
                v /= 100.0;
            } else if self.eat('!') {
                self.ops += 1;
                self.pct = false;
                v = factorial(v)?;
            } else {
                return Ok(v);
            }
        }
    }

    fn primary(&mut self) -> Result<f64, String> {
        match self.next() {
            Some(Tok::Num(n)) => Ok(n),
            Some(Tok::Op('(')) => {
                let v = self.expr()?;
                if !self.eat(')') {
                    return Err("missing )".into());
                }
                Ok(v)
            }
            Some(Tok::Ident(name)) => {
                if self.peek() == Some(&Tok::Op('(')) {
                    let f = function(&name).ok_or_else(|| format!("unknown function {name}"))?;
                    self.at += 1;
                    self.ops += 1;
                    let arg = self.expr()?;
                    if !self.eat(')') {
                        return Err("missing )".into());
                    }
                    return f(arg);
                }
                constant(&name).ok_or_else(|| format!("unknown name {name}"))
            }
            Some(t) => Err(format!("unexpected {}", show(&t))),
            None => Err("unexpected end".into()),
        }
    }
}

fn show(t: &Tok) -> String {
    match t {
        Tok::Num(n) => n.to_string(),
        Tok::Ident(s) => s.clone(),
        Tok::Op(c) => c.to_string(),
    }
}

fn constant(name: &str) -> Option<f64> {
    Some(match name {
        "pi" => std::f64::consts::PI,
        "tau" => std::f64::consts::TAU,
        "e" => std::f64::consts::E,
        _ => return None,
    })
}

type Fun = fn(f64) -> Result<f64, String>;

fn function(name: &str) -> Option<Fun> {
    Some(match name {
        "sqrt" => |x| {
            if x < 0.0 {
                Err("square root of a negative number".into())
            } else {
                Ok(x.sqrt())
            }
        },
        "cbrt" => |x| Ok(x.cbrt()),
        "abs" => |x| Ok(x.abs()),
        "round" => |x| Ok(x.round()),
        "floor" => |x| Ok(x.floor()),
        "ceil" => |x| Ok(x.ceil()),
        "ln" => |x| positive(x).map(f64::ln),
        "log" => |x| positive(x).map(f64::log10),
        "log2" => |x| positive(x).map(f64::log2),
        "exp" => |x| Ok(x.exp()),
        "sin" => |x| Ok(x.sin()),
        "cos" => |x| Ok(x.cos()),
        "tan" => |x| Ok(x.tan()),
        "asin" => |x| Ok(x.asin()),
        "acos" => |x| Ok(x.acos()),
        "atan" => |x| Ok(x.atan()),
        _ => return None,
    })
}

fn positive(x: f64) -> Result<f64, String> {
    if x > 0.0 {
        Ok(x)
    } else {
        Err("logarithm of a number ≤ 0".into())
    }
}

fn factorial(x: f64) -> Result<f64, String> {
    if x < 0.0 || x.fract() != 0.0 || x > 170.0 {
        return Err("factorial needs a whole number from 0 to 170".into());
    }
    Ok((1..=x as u32).map(f64::from).product())
}
