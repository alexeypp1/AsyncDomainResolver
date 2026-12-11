# AsyncDomainResolver
Класс для асинхронного резолвинга доменных имен в IP-адреса.


[![Perl Version](https://img.shields.io/badge/perl-5.10%2B-blue.svg)](https://perl.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

## Особенности

- 🚀 Асинхронное DNS-разрешение для высокой производительности
- 🌐 Поддержка кириллических доменов (автоматическое преобразование в Punycode)
- ⚙️ Настраиваемый размер очереди и количество попыток
- 📊 Сбор owner'ов CNAME-записей (домены, у которых есть CNAME)
- 🐛 Режим отладки

## Требования

- Perl 5.10+
- Модули:
  - Net::DNS::Async
  - URI::UTF8::Punycode

## Установка

### Вручную
```
git clone https://github.com/alexeypp1/AsyncDomainResolver.git
cd AsyncDomainResolver/lib
cp AsyncDomainResolver.pm /etc/perl
```
Примечание: /etc/perl — системный каталог модулей на Debian/Ubuntu и обычно входит в @INC.
На других системах путь может отличаться — проверьте perl -V (строка @INC).

## Методы

### `resolve_domains($domains_hashref)`

Резолвит домены. Возвращает хэш-реф:

```perl
{
    ips           => ['1.2.3.4', ...],
    cname_domains => ['www.example.com', ...],
}
```

## Использование

### Базовый пример

```perl
#!/usr/bin/perl

use strict;
use warnings;

use AsyncDomainResolver;

my $resolver = AsyncDomainResolver->new(
    queue_size => 100,    # Размер очереди DNS-запросов
    retries    => 2,      # Количество повторных попыток
    debug      => 0,      # Режим отладки (0/1)
);

my $domains = {
    'google.com'  => 1,
    'yandex.ru'   => 1,
    'яндекс.рф'   => 1,
    'example.com' => 1,
};

print "Starting DNS resolution...\n";

my $result = $resolver->resolve_domains($domains) || {};
my $ips    = $result->{ips}           || [];
my $cnames = $result->{cname_domains} || [];

print "IP addresses found: "  . @$ips    . "\n";
print "CNAME domains found: " . @$cnames . "\n";

if (@$ips) {
    print "\nFirst 10 IPs:\n";
    my $n = @$ips < 10 ? $#$ips : 9;
    print "  $_\n" for @$ips[0..$n];
}

if (@$cnames) {
    print "\nFirst 10 CNAME domains:\n";
    my $n = @$cnames < 10 ? $#$cnames : 9;
    print "  $_\n" for @$cnames[0..$n];
}
```
