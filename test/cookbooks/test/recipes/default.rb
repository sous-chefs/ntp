# frozen_string_literal: true

package 'epel-release' do
  action :install
  only_if { platform_family?('rhel') }
end

ntp_service 'default' do
  servers %w(0.pool.ntp.org 1.pool.ntp.org 2.pool.ntp.org 3.pool.ntp.org)
  pools []
  server 'minpoll' => 6
  stats_types %w(loopstats peerstats)
  stats_period 'week'
  tos minsane: 2, maxclock: 8
  sync_clock false
end
