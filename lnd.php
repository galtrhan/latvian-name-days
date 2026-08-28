<?php

declare(strict_types=1);

use native_types;

const VVC_URL = 'https://www.vvc.gov.lv/lv/latviesu-tradicionalo-kalendarvardu-saraksts';
const CACHE_SECONDS = 30 * 86400;
const CACHE_VERSION = 1;
const MONTH_NAMES = [
    'JANVĀRIS', 'FEBRUĀRIS', 'MARTS', 'APRĪLIS', 'MAIJS', 'JŪNIJS',
    'JŪLIJS', 'AUGUSTS', 'SEPTEMBRIS', 'OKTOBRIS', 'NOVEMBRIS', 'DECEMBRIS',
];

function eprintf(string $msg): void
{
    fwrite(STDERR, $msg);
}

function apply_system_timezone(): void
{
    $tz = getenv('TZ') ?: '';
    if ($tz === '' && is_file('/etc/timezone')) {
        $raw = file_get_contents('/etc/timezone');
        if ($raw !== false) {
            $tz = trim($raw);
        }
    }
    if ($tz !== '') {
        date_default_timezone_set($tz);
    }
}

function today_date(): array
{
    return [
        'month' => (int) date('n'),
        'day' => (int) date('j'),
    ];
}

function parse_date(string $s): ?array
{
    if (strlen($s) < 10 || $s[4] !== '-' || $s[7] !== '-') {
        return null;
    }
    $month = (int) substr($s, 5, 2);
    $day = (int) substr($s, 8, 2);
    if ($month < 1 || $month > 12 || $day < 1 || $day > 31) {
        return null;
    }
    return [
        'month' => $month,
        'day' => $day,
    ];
}

function lookup(array $entries, int $month, int $day): ?string
{
    foreach ($entries as $e) {
        if ((int) $e[0] === $month && (int) $e[1] === $day) {
            return (string) $e[2];
        }
    }
    return null;
}

function cache_path(): string
{
    $xdg = getenv('XDG_CACHE_HOME');
    if ($xdg === false || $xdg === '') {
        $home = getenv('HOME');
        if ($home === false || $home === '') {
            $home = '.';
        }
        $xdg = $home . '/.cache';
    }
    return $xdg . '/lnd/namedays.json';
}

function load_entries(): array
{
    $content = @file_get_contents(cache_path());
    if ($content !== false) {
        $parsed = json_decode($content, true);
        if (is_array($parsed)
            && isset($parsed['version'], $parsed['cached_at'], $parsed['entries'])
            && is_array($parsed['entries'])) {
            $age = time() - (int) $parsed['cached_at'];
            if ($age >= 0 && $age < CACHE_SECONDS) {
                $entries = [];
                foreach ($parsed['entries'] as $ce) {
                    if (!is_array($ce) || !isset($ce['m'], $ce['d'], $ce['n'])) {
                        return embedded_entries();
                    }
                    $entries[] = [(int) $ce['m'], (int) $ce['d'], (string) $ce['n']];
                }
                return $entries;
            }
        }
    }
    return embedded_entries();
}

function save_cache(array $entries): bool
{
    $path = cache_path();
    $dir = dirname($path);
    if (!is_dir($dir) && !mkdir($dir, 0777, true) && !is_dir($dir)) {
        return false;
    }
    $ce_list = [];
    foreach ($entries as $e) {
        $ce_list[] = [
            'm' => (int) $e[0],
            'd' => (int) $e[1],
            'n' => (string) $e[2],
        ];
    }
    $payload = json_encode([
        'version' => CACHE_VERSION,
        'cached_at' => time(),
        'entries' => $ce_list,
    ], JSON_UNESCAPED_UNICODE);
    if ($payload === false) {
        return false;
    }
    return file_put_contents($path, $payload) !== false;
}

function parse_vvc_html(string $html): array
{
    $needles = [];
    foreach (MONTH_NAMES as $name) {
        $needles[] = '>' . $name . '</button>';
    }
    $entries = [];
    $current_month = 0;
    $current_day = 0;
    $in_month_section = false;
    $len = strlen($html);
    $pos = 0;
    while ($pos < $len) {
        for ($i = 0; $i < 12; $i++) {
            $search = $needles[$i];
            $slen = strlen($search);
            if ($pos + $slen <= $len && substr($html, $pos, $slen) === $search) {
                $current_month = $i + 1;
                $current_day = 0;
                $in_month_section = true;
                $pos += $slen;
                continue 2;
            }
        }
        if ($in_month_section && $pos + 4 <= $len && substr($html, $pos, 4) === '<li>') {
            $pos += 4;
            $end = strpos($html, '</li>', $pos);
            if ($end !== false) {
                $text = trim(substr($html, $pos, $end - $pos));
                if ($text !== '' && $text !== "\u{2013}" && $text !== '-') {
                    $current_day++;
                    $entries[] = [$current_month, $current_day, $text];
                }
                $pos = $end + 5;
                continue;
            }
        }
        $pos++;
    }
    return $entries;
}

function fetch_vvc_page(): ?string
{
    $html = shell_exec('curl -sL -m 30 ' . escapeshellarg(VVC_URL) . ' 2>/dev/null');
    if ($html === null || $html === '') {
        return null;
    }
    return $html;
}

function print_usage(string $prog): void
{
    eprintf(
        "Usage: {$prog} [OPTIONS]\n" .
        "Look up Latvian name days.\n" .
        "\n" .
        "Options:\n" .
        "  -d YYYY-MM-DD  Look up names for a specific date\n" .
        "  --update       Fetch latest name day data from VVC and cache it\n" .
        "  --help         Show this help message\n" .
        "\n" .
        "Without arguments, shows today's name days.\n"
    );
}

function main(int $argc, array $argv): void
{
    apply_system_timezone();
    $prog = $argv[0] ?? 'lnd';
    $date = today_date();
    $do_update = false;

    for ($i = 1; $i < $argc; $i++) {
        $arg = (string) $argv[$i];
        if ($arg === '--help') {
            print_usage($prog);
            return;
        }
        if ($arg === '--update') {
            $do_update = true;
            continue;
        }
        if ($arg === '-d') {
            if ($i + 1 >= $argc) {
                eprintf("error: -d requires a date argument\n");
                print_usage($prog);
                exit(1);
            }
            $i++;
            $parsed = parse_date((string) $argv[$i]);
            if ($parsed === null) {
                eprintf("error: invalid date format '{$argv[$i]}'. Use YYYY-MM-DD\n");
                exit(1);
            }
            $date = $parsed;
            continue;
        }
        eprintf("error: unknown option '{$arg}'\n");
        print_usage($prog);
        exit(1);
    }

    if ($do_update) {
        eprintf("Fetching name day data from VVC...\n");
        $html = fetch_vvc_page();
        if ($html === null) {
            eprintf("error: failed to fetch data\n");
            exit(1);
        }
        $fetched = parse_vvc_html($html);
        if (!save_cache($fetched)) {
            eprintf("error: failed to write cache\n");
            exit(1);
        }
        $n = count($fetched);
        eprintf("Cached {$n} entries successfully.\n");
    }

    $entries = load_entries();
    $names = lookup($entries, (int) $date['month'], (int) $date['day']);
    if ($names === null) {
        $names = "\u{2014}";
    }
    echo $names . "\n";
}
