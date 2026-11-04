import os;
import std;
import data;

let VVC_URL = "https://www.vvc.gov.lv/lv/latviesu-tradicionalo-kalendarvardu-saraksts";
let CACHE_SECONDS: i64 = 30 * 86400;
let CACHE_VERSION: i64 = 1;

let MONTH_NAMES: const u8[:][12] = [
    "JANVĀRIS", "FEBRUĀRIS", "MARTS", "APRĪLIS", "MAIJS", "JŪNIJS",
    "JŪLIJS", "AUGUSTS", "SEPTEMBRIS", "OKTOBRIS", "NOVEMBRIS", "DECEMBRIS",
];

struct Date {
    month: u8,
    day: u8,
}

extern fn lnd_today_month_day(month: i32&, day: i32&) -> i32;
extern fn lnd_unix_now() -> i64;
extern fn lnd_curl_to_file(url: const u8[:], path: const u8[:]) -> i32;

fn today() -> Date {
    var month: i32 = 0;
    var day: i32 = 0;
    if lnd_today_month_day(month, day) == 0 {
        abort("cannot read local date");
    }
    return Date { month: month as u8, day: day as u8 };
}

fn parse_u8(s: u8[:]) -> u8, bool {
    let v, ok = parse_int(s);
    if !ok || v < 0 || v > 255 {
        return 0, false;
    }
    return v as u8, true;
}

fn parse_date(s: u8[:]) -> Date, bool {
    if s.len < 10 || s[4] != '-' || s[7] != '-' {
        return Date { month: 0, day: 0 }, false;
    }
    for i in 0..4 {
        if s[i] < '0' || s[i] > '9' {
            return Date { month: 0, day: 0 }, false;
        }
    }
    let month, m_ok = parse_u8(s[5..7]);
    let day, d_ok = parse_u8(s[8..10]);
    if !m_ok || !d_ok || month < 1 || month > 12 || day < 1 || day > 31 {
        return Date { month: 0, day: 0 }, false;
    }
    return Date { month: month, day: day }, true;
}

fn lookup(entries: Entry[:], month: u8, day: u8) -> u8[] {
    for e in entries {
        if e.month == month && e.day == day {
            return copy(e.names);
        }
    }
    return "—";
}

fn mkdir_p(path: u8[:]) -> bool {
    if path.len == 0 {
        return true;
    }
    if is_dir(path) {
        return true;
    }
    var start: i64 = 1;
    while start <= path.len {
        var end = start;
        while end < path.len && path[end] != '/' {
            end += 1;
        }
        let part = path[..end];
        if part.len > 0 && !is_dir(part) {
            if !make_dir(part) {
                return false;
            }
        }
        if end >= path.len {
            break;
        }
        start = end + 1;
    }
    return true;
}

fn cache_path() -> u8[>..] {
    var xdg: u8[>..] = [];
    if env("XDG_CACHE_HOME", xdg) && xdg.len > 0 {
        return str(xdg, "/lnd/namedays.csv");
    }
    var home: u8[>..] = [];
    if !env("HOME", home) || home.len == 0 {
        home.append(".");
    }
    return str(home, "/.cache/lnd/namedays.csv");
}

fn cache_dir(path: u8[:]) -> u8[:] {
    var i = path.len;
    while i > 0 {
        i -= 1;
        if path[i] == '/' {
            return path[..i];
        }
    }
    return ".";
}

fn parse_cache_line(line: u8[:], out: Entry[>..]&) -> bool {
    let first = find(line, "|");
    if first < 0 {
        return false;
    }
    let rest = line[first + 1..];
    let second = find(rest, "|");
    if second < 0 {
        return false;
    }
    let month, m_ok = parse_u8(line[..first]);
    let day, d_ok = parse_u8(rest[..second]);
    if !m_ok || !d_ok {
        return false;
    }
    out.push(Entry { month: month, day: day, names: rest[second + 1..] });
    return true;
}

fn parse_cache(content: u8[:], out: Entry[>..]&, cached_at: i64&) -> bool {
    cached_at = 0;
    var in_data = false;
    each_split(content, '\n') {
        let trimmed = trim(it);
        if trimmed.len == 0 {
            // skip blank
        } else if starts_with(trimmed, "cached_at=") {
            let v, ok = parse_int(trimmed[10..]);
            if ok {
                cached_at = v;
            }
        } else if trimmed == "---" {
            in_data = true;
        } else if in_data {
            parse_cache_line(trimmed, out);
        }
    };
    return out.len > 0;
}

fn load_embedded(out: Entry[>..]&) {
    for e in EMBEDDED_ENTRIES {
        out.push(Entry { month: e.month, day: e.day, names: copy(e.names) });
    }
}

fn load_entries() -> Entry[>..] {
    var out: Entry[>..] = [];
    let path = cache_path();
    var content: u8[>..] = [];
    if read_file(path, content) {
        var cached_at: i64 = 0;
        var cached: Entry[>..] = [];
        if parse_cache(content, cached, cached_at) {
            let now = lnd_unix_now();
            let age = now - cached_at;
            if age >= 0 && age < CACHE_SECONDS {
                for e in cached {
                    out.push(Entry { month: e.month, day: e.day, names: copy(e.names) });
                }
                return out;
            }
        }
    }
    load_embedded(out);
    return out;
}

fn save_cache(entries: Entry[:]) -> bool {
    let path = cache_path();
    let dir = cache_dir(path);
    if !mkdir_p(dir) {
        return false;
    }
    var body: u8[>..] = [];
    format(body, "version=", CACHE_VERSION, "\n");
    format(body, "cached_at=", lnd_unix_now(), "\n");
    body.append("---\n");
    for e in entries {
        format(body, e.month, "|", e.day, "|", e.names, "\n");
    }
    return write_file(path, body);
}

fn fetch_vvc_page() -> u8[>..], bool {
    let cache = cache_path();
    let dir = cache_dir(cache);
    if !mkdir_p(dir) {
        write_stderr("error: cannot create cache directory\n");
        return [], false;
    }
    let path = str(dir, "/vvc-fetch.html");
    if lnd_curl_to_file(VVC_URL, path) == 0 {
        write_stderr("error: curl failed while fetching VVC page\n");
        return [], false;
    }
    var html: u8[>..] = [];
    if !read_file(path, html) {
        write_stderr("error: cannot read downloaded VVC page\n");
        return [], false;
    }
    delete_file(path);
    return html, true;
}

fn parse_vvc_html(html: u8[:]) -> Entry[>..] {
    var out: Entry[>..] = [];
    var current_month: u8 = 0;
    var current_day: u8 = 0;
    var in_month_section = false;

    var month_btn: u8[][>..] = [];
    for name in MONTH_NAMES {
        month_btn.push(str(">", name, "</button>"));
    }

    var pos: i64 = 0;
    while pos < html.len {
        var matched_month = false;
        var mi: i64 = 0;
        for btn in month_btn {
            if pos + btn.len <= html.len && html[pos..pos + btn.len] == btn {
                current_month = (mi + 1) as u8;
                current_day = 0;
                in_month_section = true;
                matched_month = true;
                pos += btn.len;
                break;
            }
            mi += 1;
        }
        if matched_month {
            continue;
        }

        if in_month_section && pos + 4 <= html.len && html[pos..pos + 4] == "<li>" {
            pos += 4;
            let close = find(html[pos..], "</li>");
            if close >= 0 {
                let trimmed = trim(html[pos..pos + close]);
                if trimmed.len > 0 && trimmed != "–" && trimmed != "-" {
                    current_day += 1;
                    out.push(Entry {
                        month: current_month,
                        day: current_day,
                        names: trimmed,
                    });
                }
                pos += close + 5;
                continue;
            }
        }

        pos += 1;
    }
    return out;
}

fn print_usage(prog: u8[:]) {
    print("Usage: ", prog, " [OPTIONS]");
    print("Look up Latvian name days.");
    print("");
    print("Options:");
    print("  -d YYYY-MM-DD  Look up names for a specific date");
    print("  --update       Fetch latest name day data from VVC and cache it");
    print("  --help         Show this help message");
    print("");
    print("Without arguments, shows today's name days.");
}

fn main() {
    let argv = args();
    var prog: const u8[:] = "lnd";
    if argv.len > 0 && argv[0].len > 0 {
        prog = argv[0];
    }

    var date = Date { month: 0, day: 0 };
    var do_update = false;
    var i: i64 = 1;
    while i < argv.len {
        let arg = argv[i];
        if arg == "--help" {
            print_usage(prog);
            return;
        } else if arg == "--update" {
            do_update = true;
        } else if arg == "-d" {
            if i + 1 >= argv.len {
                write_stderr("error: -d requires a date argument\n");
                print_usage(prog);
                exit(1);
            }
            i += 1;
            let parsed, ok = parse_date(argv[i]);
            if !ok {
                write_stderr("error: invalid date format. Use YYYY-MM-DD\n");
                exit(1);
            }
            date = parsed;
        } else {
            write_stderr("error: unknown option\n");
            print_usage(prog);
            exit(1);
        }
        i += 1;
    }

    var entries: Entry[>..] = [];
    if do_update {
        print("Fetching name day data from VVC...");
        let html, ok = fetch_vvc_page();
        if !ok {
            write_stderr("error: failed to fetch data\n");
            exit(1);
        }
        entries = parse_vvc_html(html);
        if !save_cache(entries) {
            write_stderr("error: failed to save cache\n");
            exit(1);
        }
        print("Cached ", entries.len, " entries successfully.");
    } else {
        entries = load_entries();
    }

    if date.month == 0 {
        date = today();
    }

    print(lookup(entries, date.month, date.day));
}
