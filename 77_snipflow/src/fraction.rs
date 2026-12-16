//! 自動分数: `/` の直前から、分子になる項を探す。
//! 英数字・`\\macro`・添字と、釣り合った括弧 `() [] {}` のまとまりを1つの項とみなす。

/// buf[e] が `/`。分子の始まりと、(全体が丸括弧なら外側を外した)分子の文字を返す。
pub fn numerator(buf: &[char], e: usize) -> Option<(usize, Vec<char>)> {
    if e > 0 && buf[e - 1] == '/' {
        return None; // `//` は辞書のスニペットに任せる
    }
    let mut i = e;
    while i > 0 {
        let ch = buf[i - 1];
        if matches!(ch, ')' | ']' | '}') {
            let open = match ch {
                ')' => '(',
                ']' => '[',
                _ => '{',
            };
            let (mut depth, mut j, mut found) = (0i32, i, None);
            while j > 0 {
                j -= 1;
                if buf[j] == ch {
                    depth += 1;
                } else if buf[j] == open {
                    depth -= 1;
                    if depth == 0 {
                        found = Some(j);
                        break;
                    }
                }
            }
            match found {
                Some(j) => {
                    i = j;
                    continue;
                }
                None => break,
            }
        }
        if ch.is_alphanumeric() || matches!(ch, '.' | '\\' | '_' | '^' | '\'') {
            i -= 1;
            continue;
        }
        break;
    }
    if i == e {
        return None;
    }
    let mut num: Vec<char> = buf[i..e].to_vec();
    if num.first() == Some(&'(') && num.last() == Some(&')') {
        let mut depth = 0;
        let whole = num.iter().enumerate().all(|(k, &c)| {
            depth += (c == '(') as i32 - (c == ')') as i32;
            depth > 0 || k == num.len() - 1
        });
        if whole {
            num = num[1..num.len() - 1].to_vec();
        }
    }
    Some((i, num))
}
