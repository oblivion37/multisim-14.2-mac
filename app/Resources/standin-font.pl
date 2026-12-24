#!/usr/bin/perl
# Copies a TrueType font under another family name.
# usage: standin-font.pl SOURCE TARGET FAMILY Regular|Bold WEIGHT
#
# Copyright (C) 2026  the Multisim 14.2 for Mac contributors
# GNU General Public License, version 3 or later. See the LICENSE file.
use strict;
use warnings;
use Encode qw(encode);

my ($source, $target, $family, $style, $weight) = @ARGV;
die "usage: standin-font.pl SOURCE TARGET FAMILY STYLE WEIGHT\n" unless defined $weight;

open my $in, '<:raw', $source or die "$source: $!\n";
my $font = do { local $/; <$in> };
close $in;

my $count = unpack 'n', substr $font, 4, 2;
my %table;
for my $i (0 .. $count - 1) {
    my ($tag, undef, $offset, $size) = unpack 'a4 N N N', substr $font, 12 + 16 * $i, 16;
    $table{$tag} = substr $font, $offset, $size;
}
die "$source is not a usable font\n" unless $table{'OS/2'} and $table{head} and $table{name};

# Names. Windows finds a font by these, not by its file name.
my $bold = $style eq 'Bold';
my $full = $bold ? "$family Bold" : $family;
(my $postscript = $full) =~ s/ //g;
my %name = (1 => $family, 2 => $style, 3 => "$full stand-in", 4 => $full, 5 => 'Version 1.00', 6 => $postscript);
my ($records, $text) = ('', '');
for my $id (sort { $a <=> $b } keys %name) {
    my $value = encode 'UTF-16BE', $name{$id};
    $records .= pack 'n6', 3, 1, 0x409, $id, length $value, length $text;
    $text .= $value;
}
$table{name} = pack('n3', 0, scalar keys %name, 6 + length $records) . $records . $text;

# Weight and style flags.
substr($table{'OS/2'}, 4, 2) = pack 'n', $weight;
substr($table{'OS/2'}, 62, 2) = pack 'n', $bold ? 0x20 : 0x40;
substr($table{head}, 44, 2) = pack 'n', $bold ? 1 : 0;
substr($table{head}, 8, 4) = pack 'N', 0;
delete @table{qw(DSIG EBDT EBLC EBSC)};

sub padded { my $data = shift; return $data . "\0" x (-length($data) % 4) }
sub checksum { my $sum = 0; $sum = ($sum + $_) & 0xFFFFFFFF for unpack 'N*', shift; return $sum }

my $tables = keys %table;
my ($power, $exponent) = (1, 0);
while ($power * 2 <= $tables) { $power *= 2; $exponent++ }
my $directory = substr($font, 0, 4) . pack 'n4', $tables, $power * 16, $exponent, ($tables - $power) * 16;
my ($body, $head_at) = ('', 0);
for my $tag (sort keys %table) {
    my $data = padded($table{$tag});
    my $offset = 12 + 16 * $tables + length $body;
    $head_at = $offset if $tag eq 'head';
    $directory .= pack 'a4 N N N', $tag, checksum($data), $offset, length $table{$tag};
    $body .= $data;
}
my $result = $directory . $body;
substr($result, $head_at + 8, 4) = pack 'N', (0xB1B0AFBA - checksum($result)) & 0xFFFFFFFF;

open my $out, '>:raw', $target or die "$target: $!\n";
print {$out} $result or die "$target: $!\n";
close $out or die "$target: $!\n";
