#!/usr/bin/perl
# Fold `perf script` output of sched:sched_switch events into off-CPU stacks.
#
# For each switch where a checkout thread leaves the CPU, remember its user
# stack and the time. When the same thread is switched back in, add the time
# it was away to that stack. Output is the folded format, in microseconds:
#
#   checkout;main;handle_request;wait_for_inventory;nanosleep 12034567
use strict;
use warnings;

my $comm = 'checkout';
my (%out_time, %out_stack, %folded);
my ($time, $prev_comm, $prev_pid, $next_comm, $next_pid, @frames);

sub finish_event {
    return unless defined $time;
    # Switch in: close the wait that began when this thread left the CPU.
    if (defined $next_pid && exists $out_time{$next_pid}) {
        my $us = int(($time - $out_time{$next_pid}) * 1_000_000 + 0.5);
        $folded{ $out_stack{$next_pid} } += $us if $us > 0;
        delete $out_time{$next_pid};
    }
    # Switch out: the recorded stack belongs to the thread leaving the CPU.
    if (defined $prev_comm && $prev_comm eq $comm) {
        my @user = map { $_->[0] } grep { $_->[1] !~ /kernel\.kallsyms|\[unknown\]/ } @frames;
        if (@user) {
            $out_time{$prev_pid}  = $time;
            $out_stack{$prev_pid} = join(';', $comm, reverse @user);
        }
    }
    undef $time; undef $prev_comm; undef $prev_pid; undef $next_comm; undef $next_pid;
    @frames = ();
}

while (my $line = <>) {
    chomp $line;
    if ($line =~ /^\s*\S.*?\s+(\d+\.\d+):\s+sched:sched_switch:\s+(.*)$/) {
        finish_event();
        $time = $1;
        my $trace = $2;
        ($prev_comm, $prev_pid) = $trace =~ /prev_comm=(\S+)\s+prev_pid=(\d+)/;
        ($next_comm, $next_pid) = $trace =~ /next_comm=(\S+)\s+next_pid=(\d+)/;
        # Older formats: "comm:pid [prio] S ==> comm:pid [prio]"
        if (!defined $prev_pid && $trace =~ /^(\S+):(\d+)\s.*==>\s+(\S+):(\d+)/) {
            ($prev_comm, $prev_pid, $next_comm, $next_pid) = ($1, $2, $3, $4);
        }
    } elsif ($line =~ /^\s+[0-9a-f]+\s+(\S+?)(?:\+0x[0-9a-f]+)?\s+\((.*)\)\s*$/) {
        push @frames, [$1, $2];
    }
}
finish_event();

print "$_ $folded{$_}\n" for sort keys %folded;
