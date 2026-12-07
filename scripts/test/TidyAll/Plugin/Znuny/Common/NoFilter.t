# --
# Copyright (C) 2012 Znuny GmbH, https://znuny.com/
# --
# This software comes with ABSOLUTELY NO WARRANTY. For details, see
# the enclosed file COPYING for license information (GPL). If you
# did not receive this file, see https://www.gnu.org/licenses/gpl-3.0.txt.
# --

## no critic (RequireExplicitPackage)
## nofilter(TidyAll::Plugin::Znuny::Common::NoFilter)

use strict;
use warnings;

use vars (qw($Self));
use utf8;

use scripts::test::TidyAll::Plugin::Znuny;

my @Tests = (
    {
        Name     => 'Replace nofilter lines in PM files',
        Filename => 'Kernel/System/Znuny.pm',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
# nofilter(TidyAll::Plugin::Znuny::Perl::PerlCritic)
EOF
        ExpectedSource => <<'EOF',
## nofilter(TidyAll::Plugin::Znuny::Perl::PerlCritic)
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'Replace nofilter lines in JS files',
        Filename => 'var/httpd/htdocs/js/Core.Config.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
/ nofilter(TidyAll::Plugin::Znuny::Legal::LicenseValidator)
EOF
        ExpectedSource => <<'EOF',
// nofilter(TidyAll::Plugin::Znuny::Legal::LicenseValidator)
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'Replace nofilter lines in CSS files',
        Filename => 'var/httpd/htdocs/skins/Agent/default/css/Core.Default.css',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
/* no filter (TidyAll::Plugin::Znuny::Legal::LicenseValidator) */
EOF
        ExpectedSource => <<'EOF',
/* nofilter(TidyAll::Plugin::Znuny::Legal::LicenseValidator) */
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'Replace nofilter lines in XML files',
        Filename => 'Kernel/Config/Files/XML/Framework.xml',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
<!--  nofilter(TidyAll::Plugin::Znuny::Legal::LicenseValidator) -->
EOF
        ExpectedSource => <<'EOF',
<!-- nofilter(TidyAll::Plugin::Znuny::Legal::LicenseValidator) -->
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'Replace old product name with new one',
        Filename => 'Kernel/System/Znuny.pm',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
## nofilter(TidyAll::Plugin::OTRS::Perl::PerlCritic)
EOF
        ExpectedSource => <<'EOF',
## nofilter(TidyAll::Plugin::Znuny::Perl::PerlCritic)
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'Remove invalid nofilter tag',
        Filename => 'Kernel/System/Znuny.pm',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
## nofilter(TidyAll::Plugin::OTRS::Invalid)
EOF
        ExpectedSource => <<'EOF',

EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'nofilter-line marker is not changed',
        Filename => 'Kernel/System/Znuny.pm',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
my $Dump = Dumper($Data);    ## nofilter-line(TidyAll::Plugin::Znuny::Perl::Dumper)
my $Other = Dumper($Data);    # nofilter-line
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'nofilter-line marker is not changed in JS files',
        Filename => 'var/httpd/htdocs/js/Core.Config.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
Core.Foo.Bar(); // nofilter-line(TidyAll::Plugin::Znuny::Legal::LicenseValidator)
Core.Foo.Bar(); // nofilter-line
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'Valid nofilter-start and nofilter-end block',
        Filename => 'Kernel/System/Znuny.pm',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
## nofilter-start
my $Dump = Dumper($Data);
## nofilter-end
## nofilter-start(TidyAll::Plugin::Znuny::Perl::Dumper)
my $Dump = Dumper($Data);
## nofilter-end(TidyAll::Plugin::Znuny::Perl::Dumper)
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'nofilter-start without nofilter-end',
        Filename => 'Kernel/System/Znuny.pm',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
my $Test = 1;
## nofilter-start
my $Dump = Dumper($Data);
EOF
        ExpectedMessageSubstring => 'Line 2: Found nofilter-start without matching nofilter-end.',
    },
    {
        Name     => 'nofilter-end without nofilter-start',
        Filename => 'Kernel/System/Znuny.pm',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
my $Dump = Dumper($Data);
## nofilter-end
EOF
        ExpectedMessageSubstring => 'Line 2: Found nofilter-end without matching nofilter-start.',
    },
    {
        Name     => 'Nested nofilter-start',
        Filename => 'Kernel/System/Znuny.pm',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
## nofilter-start
## nofilter-start
my $Dump = Dumper($Data);
## nofilter-end
## nofilter-end
EOF
        ExpectedMessageSubstring =>
            'Line 2: Found nofilter-start inside the nofilter block that was started in line 1.',
    },
    {
        Name     => 'nofilter-start and nofilter-end for different plugins do not belong together',
        Filename => 'Kernel/System/Znuny.pm',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
## nofilter-start(TidyAll::Plugin::Znuny::Perl::Dumper)
my $Dump = Dumper($Data);
## nofilter-end(TidyAll::Plugin::Znuny::Perl::PerlCritic)
EOF
        ExpectedMessageSubstring => [
            'Line 3: Found nofilter-end without matching nofilter-start.',
            'Line 1: Found nofilter-start without matching nofilter-end.',
        ],
    },
    {
        Name     => 'Block markers are not validated if the NoFilter plugin is disabled',
        Filename => 'Kernel/System/Znuny.pm',
        Plugins  => [qw(TidyAll::Plugin::Znuny::Common::NoFilter)],
        Source   => <<'EOF',
## nofilter(TidyAll::Plugin::Znuny::Common::NoFilter)
## nofilter-start
EOF
        ExpectedMessageSubstring => undef,
    },
);

$Self->scripts::test::TidyAll::Plugin::Znuny::Run( Tests => \@Tests );

1;
