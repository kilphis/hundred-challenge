//! LaTeX のマクロ名 → 表示用の Unicode。定義(表)だけのファイル。
pub fn symbol(name: &str) -> Option<&'static str> {
    Some(match name {
        // ギリシャ文字
        "alpha" => "α", "beta" => "β", "gamma" => "γ", "delta" => "δ", "epsilon" => "ϵ",
        "varepsilon" => "ε", "zeta" => "ζ", "eta" => "η", "theta" => "θ", "vartheta" => "ϑ",
        "iota" => "ι", "kappa" => "κ", "lambda" => "λ", "mu" => "μ", "nu" => "ν", "xi" => "ξ",
        "omicron" => "ο", "pi" => "π", "rho" => "ρ", "varrho" => "ϱ", "sigma" => "σ", "tau" => "τ",
        "upsilon" => "υ", "phi" => "ϕ", "varphi" => "φ", "chi" => "χ", "psi" => "ψ", "omega" => "ω",
        "Gamma" => "Γ", "Delta" => "Δ", "Theta" => "Θ", "Lambda" => "Λ", "Xi" => "Ξ", "Pi" => "Π",
        "Sigma" => "Σ", "Upsilon" => "Υ", "Phi" => "Φ", "Psi" => "Ψ", "Omega" => "Ω",
        // 演算・関係
        "cdot" => "·", "times" => "×", "pm" => "±", "mp" => "∓", "div" => "÷", "ast" => "∗",
        "star" => "⋆", "circ" => "∘", "oplus" => "⊕", "ominus" => "⊖", "otimes" => "⊗", "oslash" => "⊘",
        "odot" => "⊙", "dagger" => "†", "wedge" => "∧", "vee" => "∨", "land" => "∧", "lor" => "∨",
        "neg" => "¬", "leq" => "≤", "geq" => "≥", "neq" => "≠", "ll" => "≪", "gg" => "≫",
        "approx" => "≈", "equiv" => "≡", "sim" => "∼", "simeq" => "≃", "propto" => "∝",
        "parallel" => "∥", "perp" => "⟂", "cap" => "∩", "cup" => "∪", "in" => "∈", "notin" => "∉",
        "subset" => "⊂", "subseteq" => "⊆", "supset" => "⊃", "supseteq" => "⊇", "setminus" => "∖",
        "emptyset" => "∅", "forall" => "∀", "exists" => "∃", "nexists" => "∄", "bigcup" => "⋃", "bigcap" => "⋂",
        // 矢印
        "to" => "→", "rightarrow" => "→", "leftarrow" => "←", "Rightarrow" => "⇒", "Leftarrow" => "⇐",
        "leftrightarrow" => "↔", "implies" => "⟹", "impliedby" => "⟸", "iff" => "⟺", "mapsto" => "↦",
        // その他
        "infty" => "∞", "partial" => "∂", "nabla" => "∇", "hbar" => "ℏ", "ell" => "ℓ", "square" => "□",
        "dots" => "…", "ldots" => "…", "cdots" => "⋯", "vdots" => "⋮", "ddots" => "⋱", "degree" => "°",
        "odot_" => "☉", "langle" => "⟨", "rangle" => "⟩", "lvert" => "|", "rvert" => "|", "lVert" => "‖",
        "rVert" => "‖", "lceil" => "⌈", "rceil" => "⌉", "lfloor" => "⌊", "rfloor" => "⌋",
        "{" => "{", "}" => "}", "|" => "‖", "%" => "%", "&" => "&", "_" => "_", "#" => "#", "$" => "$",
        _ => return None,
    })
}

/// 大型演算子(上下に添字が付くもの = limits)
pub fn big_op(name: &str) -> Option<(&'static str, bool)> {
    Some(match name {
        "sum" => ("∑", true),
        "prod" => ("∏", true),
        "int" => ("∫", false),
        "iint" => ("∬", false),
        "iiint" => ("∭", false),
        "oint" => ("∮", false),
        _ => return None,
    })
}

/// 直立で書く関数名
pub fn is_fn(name: &str) -> bool {
    matches!(
        name,
        "sin" | "cos" | "tan" | "csc" | "sec" | "cot" | "arcsin" | "arccos" | "arctan" | "sinh" | "cosh"
            | "tanh" | "log" | "ln" | "exp" | "det" | "max" | "min" | "lim" | "sup" | "inf" | "dim"
            | "ker" | "arg" | "gcd" | "mod" | "Pr" | "deg"
    )
}

pub fn blackboard(c: char) -> Option<&'static str> {
    Some(match c {
        'C' => "ℂ", 'H' => "ℍ", 'N' => "ℕ", 'P' => "ℙ", 'Q' => "ℚ", 'R' => "ℝ", 'Z' => "ℤ",
        'E' => "𝔼", 'F' => "𝔽", 'A' => "𝔸", 'B' => "𝔹", 'D' => "𝔻", 'S' => "𝕊", 'T' => "𝕋", 'X' => "𝕏",
        '1' => "𝟙",
        _ => return None,
    })
}

pub fn calligraphic(c: char) -> Option<&'static str> {
    Some(match c {
        'L' => "ℒ", 'H' => "ℋ", 'F' => "ℱ", 'B' => "ℬ", 'E' => "ℰ", 'I' => "ℐ", 'M' => "ℳ", 'R' => "ℛ",
        'A' => "𝒜", 'C' => "𝒞", 'D' => "𝒟", 'G' => "𝒢", 'N' => "𝒩", 'O' => "𝒪", 'P' => "𝒫", 'S' => "𝒮", 'T' => "𝒯", 'U' => "𝒰", 'X' => "𝒳",
        _ => return None,
    })
}

pub fn combining(name: &str) -> Option<char> {
    Some(match name {
        "hat" | "widehat" => '\u{0302}',
        "tilde" | "widetilde" => '\u{0303}',
        "dot" => '\u{0307}',
        "ddot" => '\u{0308}',
        "vec" => '\u{20D7}',
        _ => return None,
    })
}
