# --
# Copyright (C) 2012-2025 Znuny GmbH, https://znuny.com/
# --
# This software comes with ABSOLUTELY NO WARRANTY. For details, see
# the enclosed file COPYING for license information (GPL). If you
# did not receive this file, see https://www.gnu.org/licenses/gpl-3.0.txt.
# --

package TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences;

use strict;
use warnings;

use parent qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::Base);

=head1 SYNOPSIS

Ensures that JavaScript code calling Core.Agent.PreferencesUpdate
uses keys that match at least one C<AgentPreferences::AJAXUpdate::AllowedKeys###*>
C<< <Item> >> regular expression from F<Kernel/Config/Files/XML/*.xml>.

=cut

sub GetFunctionName {
    return 'Core.Agent.PreferencesUpdate';
}

sub GetSettingName {
    return 'AgentPreferences::AJAXUpdate::AllowedKeys';
}

1;
