# --
# Copyright (C) 2012 Znuny GmbH, https://znuny.com/
# --
# This software comes with ABSOLUTELY NO WARRANTY. For details, see
# the enclosed file COPYING for license information (AGPL). If you
# did not receive this file, see http://www.gnu.org/licenses/agpl.txt.
# --
## no critic (RequireExplicitPackage)
use strict;
use warnings;

use vars (qw($Self));
use utf8;

use scripts::test::TidyAll::Plugin::Znuny;

my @Tests = (
    {
        Name     => 'No UpdateSessionID usage',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentSession)],
        Source   => <<'EOF',
Core.UI.Dialog.ShowAlert('Title', 'Body');
EOF
    },
    {
        Name     => 'UpdateSessionID in single-line comment is ignored',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentSession)],
        Source   => <<'EOF',
// Core.Agent.UpdateSessionID('TotallyUnknownSessionKeyZZZ', Value);
EOF
    },
    {
        Name     => 'Known session key matches AllowedKeys XML patterns (no messages)',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentSession)],
        Source   => <<'EOF',
Core.Agent.UpdateSessionID('UserClosedNotifications', Value);
EOF
    },
    {
        Name     => 'Unknown session key reports error',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentSession)],
        Source   => <<'EOF',
Core.Agent.UpdateSessionID('UserClosedMessages', Value);
EOF
        ExpectedMessageSubstring => [
            "Key 'UserClosedMessages'",
            'AgentSession::AJAXUpdate::AllowedKeys###*',
        ],
    },
    {
        Name     => 'Notice when AllowedKeys XML cannot be loaded (wrong RootDir)',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentSession)],
        Settings => {
            'TidyAll::RootDir'     => '/tmp',
            'FilePaths::Directory' => ['Kernel/Config/Files/ZZZ.xml'],
        },
        Source => <<'EOF',
Core.Agent.UpdateSessionID('AnotherKey', Value);
EOF
        ExpectedMessageSubstring => [
            'Could not load AgentSession::AJAXUpdate::AllowedKeys',
            'Core.Agent.UpdateSessionID',
        ],
    },
);

$Self->scripts::test::TidyAll::Plugin::Znuny::Run( Tests => \@Tests );

1;
