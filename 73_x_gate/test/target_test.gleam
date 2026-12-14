import target

const sites = "x.com,twitter.com"

pub fn accepts_target_domains_and_subdomains_test() {
  assert target.safe("https://x.com/home", sites) == "https://x.com/home"
  assert target.safe("https://x.com/home?a=1&b=2#top", sites)
    == "https://x.com/home?a=1&b=2#top"
  assert target.safe("https://twitter.com/a/status/1", sites)
    == "https://twitter.com/a/status/1"
  assert target.safe("https://mobile.twitter.com/", sites)
    == "https://mobile.twitter.com/"
  // 大文字・末尾ドットはブラウザの解析で正規化される
  assert target.safe("HTTPS://X.COM/Home", sites) == "https://x.com/Home"
  assert target.safe("https://x.com./", sites) == "https://x.com./"
}

pub fn refuses_other_hosts_test() {
  assert target.safe("https://evil.example/", sites) == ""
  // 前方一致・後方一致のだまし
  assert target.safe("https://notx.com/", sites) == ""
  assert target.safe("https://x.com.evil.example/", sites) == ""
  assert target.safe("https://evil.example/?u=x.com", sites) == ""
  assert target.safe("https://evil.example/x.com", sites) == ""
}

pub fn refuses_userinfo_and_backslash_tricks_test() {
  // ブラウザは evil.example へ行く書き方
  assert target.safe("https://x.com@evil.example/", sites) == ""
  assert target.safe("https://evil.example\\@x.com/", sites) == ""
  assert target.safe("https://evil.example#@x.com/", sites) == ""
  // 本物の x.com でも、ユーザー情報つきは通さない
  assert target.safe("https://user:pw@x.com/", sites) == ""
}

pub fn refuses_non_http_and_garbage_test() {
  assert target.safe("javascript:alert(1)", sites) == ""
  assert target.safe("data:text/html,x", sites) == ""
  assert target.safe("chrome-extension://abc/gate.html", sites) == ""
  assert target.safe("//x.com/", sites) == ""
  assert target.safe("", sites) == ""
  assert target.safe("not a url", sites) == ""
}

pub fn works_with_a_dev_domain_and_port_test() {
  assert target.safe("http://fake-x.test:8099/home?x=1", "fake-x.test")
    == "http://fake-x.test:8099/home?x=1"
  assert target.safe("https://x.com/", "fake-x.test") == ""
}

pub fn extract_takes_everything_after_to_test() {
  assert target.extract("?to=https://x.com/home?a=1&b=2")
    == "https://x.com/home?a=1&b=2"
  // 開発のつまみが前にあっても、to 以降は & を含めて全部
  assert target.extract("?mock=idle&fast=1&to=https://x.com/i?to=y&z=1")
    == "https://x.com/i?to=y&z=1"
  assert target.extract("?to=https%3A%2F%2Fx.com%2Fhome")
    == "https://x.com/home"
  assert target.extract("") == ""
  assert target.extract("?mock=idle") == ""
}
