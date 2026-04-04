# AsyncDomainResolver
Класс для асинхронного резолвинга доменных имен в IP-адреса.


[![Perl Version](https://img.shields.io/badge/perl-5.10%2B-blue.svg)](https://perl.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

## Особенности

- 🚀 Асинхронное DNS-разрешение для высокой производительности
- 🌐 Поддержка кириллических доменов (автоматическое преобразование в Punycode)
- ⚙️ Настраиваемый размер очереди и количество попыток
- 📊 Обработка CNAME записей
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
cd lib
cp AsyncDomainResolver.pm /etc/perl
```

## Использование

### Базовый пример

```perl

#!/usr/bin/perl

use strict;
use warnings;

use AsyncDomainResolver;

my $resolver = AsyncDomainResolver->new(
    queue_size => 100,
    retries    => 2,
    debug      => 0
);

my $domains = {
    'google.com'  => 1,
    'yandex.ru'   => 1,
    'яндекс.рф'   => 1,
    'example.com' => 1,
};

print "Starting DNS resolution...\n";

my $result = $resolver->resolve_domains($domains);

print "\nResults:\n";
print "--------------------------------\n";
print "IP addresses found: " . scalar(@{$result->{ips}}) . "\n";
print "CNAME domains found: " . scalar(@{$result->{cname_domains}}) . "\n";

if ( @{ $result->{ips} } ) {
    print "\nFirst 10 IPs:\n";
    foreach my $ip (@{$result->{ips}}[0..9]) {
        print "  $ip\n" if $ip;
    };
}

if ( @{ $result->{cname_domains} } ) {
    print "\nFirst 10 IPs:\n";
    foreach my $cname_domain (@{$result->{cname_domains}}[0..9]) {
        print "  $cname_domain\n" if $cname_domain;
    };
}

$resolver->clear_results();
print "\nCleared results.\n\n";

```

