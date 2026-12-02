use super::*;

fn v(expr: &str) -> String {
    match eval(expr) {
        Ok(x) => format(x),
        Err(e) => panic!("{expr}: {e}"),
    }
}

#[test]
fn arithmetic_and_precedence() {
    assert_eq!(v("1+2*3"), "7");
    assert_eq!(v("(1+2)*3"), "9");
    assert_eq!(v("10/4"), "2.5");
    assert_eq!(v("2^3^2"), "512");
    assert_eq!(v("2**10"), "1024");
    assert_eq!(v("-2^2"), "-4");
    assert_eq!(v("--3"), "3");
    assert_eq!(v("1920*1080/2"), "1036800");
    assert_eq!(v("7 mod 3"), "1");
    assert_eq!(v("6 × 7"), "42");
    assert_eq!(v("9 ÷ 3 − 1"), "2");
}

#[test]
fn decimals_exponents_and_rounding_noise() {
    assert_eq!(v("0.1+0.2"), "0.3");
    assert_eq!(v(".5*4"), "2");
    assert_eq!(v("1e3+1"), "1001");
    assert_eq!(v("2.5e-3*1000"), "2.5");
    assert_eq!(v("1/3"), "0.3333333333");
    assert_eq!(v("1_000*2"), "2000");
}

#[test]
fn functions_constants_postfix() {
    assert_eq!(v("sqrt(16)"), "4");
    assert_eq!(v("√(9)+1"), "4");
    assert_eq!(v("abs(-3)"), "3");
    assert_eq!(v("round(2.5)"), "3");
    assert_eq!(v("floor(2.7)+ceil(2.1)"), "5");
    assert_eq!(v("log(1000)"), "3");
    assert_eq!(v("ln(e)"), "1");
    assert_eq!(v("log2(8)"), "3");
    assert_eq!(v("sin(0)+cos(0)"), "1");
    assert_eq!(v("2pi"), "6.2831853072");
    assert_eq!(v("2(3+1)"), "8");
    assert_eq!(v("200*15%"), "30");
    assert_eq!(v("100+10%"), "110");
    assert_eq!(v("100-10%"), "90");
    assert_eq!(v("50+10%*2"), "50.2");
    assert_eq!(v("(100+10%)*2"), "220");
    assert_eq!(v("15%"), "0.15");
    assert_eq!(v("5!"), "120");
    assert_eq!(v("tau/pi"), "2");
}

#[test]
fn large_and_small_numbers() {
    assert_eq!(v("10^15"), "1e15");
    assert_eq!(v("2^53"), "9.007199255e15");
    assert_eq!(v("1/10^7"), "1e-7");
    assert_eq!(v("-0"), "0");
}

#[test]
fn errors() {
    assert!(eval("1/0").is_err());
    assert!(eval("sqrt(-1)").is_err());
    assert!(eval("(1+2").is_err());
    assert!(eval("1+").is_err());
    assert!(eval("foo(2)").is_err());
    assert!(eval("2 3").is_err());
    assert!(eval("").is_err());
    assert!(eval("171!").is_err());
    assert!(eval("2.5!").is_err());
    assert!(eval(&"(".repeat(500)).is_err());
}

#[test]
fn what_counts_as_math() {
    for yes in [
        "1+1", "2*pi", "sqrt(2)", "5!", "15%", "-3", "2(3)", "10 mod 3",
    ] {
        assert!(looks_like_math(yes), "{yes}");
    }
    for no in [
        "", "42", "pi", "firefox", "7zip", "2048", "e", "f", "x-1", "1.2.3", "(3)",
    ] {
        assert!(!looks_like_math(no), "{no}");
    }
}

#[test]
fn answers() {
    let a = answer("2+2", false);
    assert_eq!(a.value.as_deref(), Some("4"));
    assert_eq!(a.error, None);
    // Not math, not forced: no row.
    assert_eq!(answer("firefox", false), Answer::default());
    assert_eq!(answer("1/0", false), Answer::default());
    // Forced: a bare number is fine and errors are answered.
    assert_eq!(answer("42", true).value.as_deref(), Some("42"));
    assert!(answer("1/0", true).error.is_some());
    assert!(answer("  ", true).error.is_some());
    // Huge input is refused, not parsed.
    assert!(answer(&"1+".repeat(400), true).error.is_some());
}
