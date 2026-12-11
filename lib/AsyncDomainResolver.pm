package AsyncDomainResolver;

use strict;
use warnings;
use v5.10;
use Net::DNS::Async;
use utf8;
use URI::UTF8::Punycode;


=head1 NAME

AsyncDomainResolver - Класс для асинхронного резолвинга доменных имен в IP-адреса.
Скорость работы зависит от технических параметров окружения и DNS-сервера.
При 2GB памяти и 2 CPU 2,0GHz ресолвинг 1,5 млн DNS-имен занимает около 1 часа,
но ресурсы при этом занимает в основном локальный DNS-сервер named.


=head1 VERSION

Version 1.0.1

=cut

=head1 SYNOPSIS

    use AsyncDomainResolver;

    my $resolver = AsyncDomainResolver->new(
        queue_size => 100,
        retries    => 2
    );

    my $domains = {
        'example.com' => 1,
        'яндекс.рф'   => 1,
        'aipopov.ru'  => 1,
    };

    my $result = $resolver->resolve_domains($domains);

=head1 DESCRIPTION

Класс для асинхронного резолвинга доменных имен с поддержкой кириллических доменов (Punycode).

=cut

# Константы
use constant {
    DEFAULT_QUEUE_SIZE => 100,
    DEFAULT_RETRIES    => 2,
    DEFAULT_DEBUG      => 0,
};

# Лексические массивы для сбора результатов
my @ips = ();
my @cname_domains = ();

=head1 CONSTRUCTOR

=head2 new

Создает новый объект AsyncDomainResolver

    my $resolver = AsyncDomainResolver->new(
        queue_size => 100,
        retries    => 2,
        debug      => 0
    );

Параметры:
    queue_size - размер очереди (по умолчанию 100)
    retries    - количество попыток (по умолчанию 2)
    debug      - режим отладки (по умолчанию 0)

=cut

sub new {
    my ($class, %args) = @_;

    my $self = bless {}, $class;

    $self->{queue_size} = $args{queue_size} // DEFAULT_QUEUE_SIZE;
    $self->{retries}    = $args{retries}    // DEFAULT_RETRIES;
    $self->{debug}      = $args{debug}      // DEFAULT_DEBUG;

    # Внутренние переменные
    $self->{async_resolver} = undef;
    $self->{result} = { ips => [], cname_domains => [] };

    return $self;
}

=head1 PUBLIC METHODS

=head2 resolve_domains

Резолвит список доменов в IP-адреса

    my $result = $resolver->resolve_domains($domains_hashref);

Параметры:
    $domains_hashref - ссылка на хеш доменов

Возвращает:
    хэш-реф с ключами:
        ips           - arrayref IP-адресов
        cname_domains - arrayref owner'ов CNAME-записей

=cut

sub resolve_domains {
    my ($self, $domains_hashref) = @_;

    $self->{result} = { ips => [], cname_domains => [] };

    # Сбрасываем предыдущие результаты в начале каждого вызова
    @ips = ();
    @cname_domains = ();

    # Извлекаем все домены из ключей хеша
    my @domains = keys %$domains_hashref;

    # Обрабатываем каждый домен
    my @processed_domains = $self->_process_domains(@domains);

    # Если нет доменов для резолвинга, возвращаем пустой хеш
    unless (@processed_domains) {
        $self->_debug("Нет доменов для резолвинга") if $self->{debug};
        return $self->{result};
    }

    # Инициализируем асинхронный резолвер
    $self->{async_resolver} = Net::DNS::Async->new(
        QueueSize => $self->{queue_size},
        Retries   => $self->{retries}
    );

    # Добавляем домены в очередь на резолвинг
    foreach my $domain (@processed_domains) {
        $self->_debug("Добавляем домен для резолвинга: $domain") if $self->{debug};

        my $cb = sub { $self->_resolv_callback(@_) };

        $self->{async_resolver}->add($cb, $domain, 'A');
    }

    # ждем успешного или по таймауту завершения всех запросов
    $self->{async_resolver}->await();

    # Возвращаем результат
    $self->{result}->{ips} = [@ips];
    $self->{result}->{cname_domains} = [@cname_domains];

    return $self->{result};
}

=head2 _resolv_callback

Колбэк функция для обработки DNS ответов

=cut

sub _resolv_callback {

    my ($self, $response) = @_;

    return unless $response;

    my @answers = $response->answer;
    unless (@answers) {
        $self->_debug("Пустой ответ") if $self->{debug};
        return;
    }

    foreach my $resp (@answers) {

        if (
            $resp->type
            and $resp->type eq "CNAME"
            and $resp->owner
        ) {

            push @cname_domains, $resp->owner;
        }

        if (
            $resp->type
            and $resp->type eq "A"
            and $resp->address
        ) {
            push @ips, $resp->address;
        }
    }

}

=head2 clear_results

Очищает результаты резолвинга и ресурсы

    $resolver->clear_results();

=cut

sub clear_results {
    my ($self) = @_;

    @ips = ();
    @cname_domains = ();
    $self->{result} = { ips => [], cname_domains => [] };

    $self->_debug("Результаты очищены") if $self->{debug};
}

=head1 PRIVATE METHODS

=head2 _process_domains

Обрабатывает домены, преобразуя кириллические в punycode
и удаляя *. в начале домена, если такие символы там есть.

=cut

sub _process_domains {
    my ($self, @domains) = @_;

    my @processed;

    foreach my $d (@domains) {

        # через $d чтобы массив не модифицировался, полезно при отладке
        my $domain = $d;

        # Удаляем * в начале, если есть
        $domain =~ s/^\*\.?//;

        # Проверяем, есть ли кириллица в домене
        if ($domain =~ /\p{Cyrillic}/) {
            my $domain_punycode = $self->_convert_to_punycode($domain);
            $domain = $domain_punycode if $domain_punycode;
        }

        push @processed, $domain if $domain;
    }

    return @processed;
}

=head2 _convert_to_punycode

Преобразует кириллический домен в punycode

=cut

sub _convert_to_punycode {
    my ($self, $domain) = @_;

    my @split_arr = split('\.', $domain);
    my @punycode_parts;

    foreach my $domain_part (@split_arr) {

        next unless length $domain_part;

        my $punycode_part;

        eval {
            $punycode_part = puny_enc($domain_part);
        };

        if (!defined $punycode_part) {
            $self->_debug("puny_enc не смог '$domain_part': $@") if $self->{debug};
            return undef;
        }

        push @punycode_parts, $punycode_part;
    }

    return join('.', @punycode_parts);
}

=head2 _debug

Выводит отладочную информацию

=cut

sub _debug {
    my ($self, $message) = @_;
    print "[DEBUG] $message\n" if $self->{debug};
}

=head1 AUTHOR

Aleksei Popov - git@aipopov.ru

=head1 LICENSE

MIT License

=cut


1;