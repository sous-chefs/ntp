# frozen_string_literal: true

require 'spec_helper'

describe 'ntp service controls' do
  chefspec_options[:cookbook_path] = [File.expand_path('../../..', __dir__)]
  step_into :ntp_service
  platform 'debian', '12'

  context 'with selected statistics and partial settings' do
    recipe do
      resource = Chef::Resource.resource_for_node(:ntp_service, node).new('default', run_context)
      resource.package_version '1.2.2'
      resource.config_mode '0640'
      resource.servers %w(time.test time.test)
      resource.peers ['peer.test']
      resource.server 'prefer' => 'time.test'
      resource.peer use_iburst: false
      resource.localhost 'noquery' => true
      resource.orphan 'enabled' => true
      resource.tos 'minsane' => 2, maxclock: 8
      resource.stats_types %w(loopstats loopstats)
      resource.stats_period 'week'
      resource.dscp 0
      run_context.resource_collection.insert(resource)
    end

    it { is_expected.to install_package('ntpsec').with(version: '1.2.2') }
    it { is_expected.to create_template('/etc/ntpsec/ntp.conf').with(mode: '0640') }

    it 'renders partial settings and only selected statistics' do
      expect(chef_run).to render_file('/etc/ntpsec/ntp.conf').with_content { |text|
        expect(text.scan(/^server time.test/).length).to eq(1)
        expect(text).to include('server time.test iburst minpoll 6 maxpoll 10 prefer', 'peer peer.test minpoll 6 maxpoll 10')
        expect(text).to include('restrict 127.0.0.1 noquery', 'tos orphan 5', 'tos maxdist 1', 'tos minsane 2', 'tos maxclock 8')
        expect(text).to include("statistics loopstats\n", 'filegen loopstats file loopstats type week enable', 'dscp 0')
        expect(text).not_to include('filegen peerstats')
      }
    end

    it 'rejects invalid controls' do
      target = Chef::Resource.resource_for_node(:ntp_service, chef_run.node).new('test', chef_run.run_context)
      { dscp: 64, stats_types: ['other'], stats_period: 'never', config_mode: 'xyz' }.each do |key, value|
        expect { target.public_send(key, value) }.to raise_error(Chef::Exceptions::ValidationFailed)
      end
    end
  end

  context 'with independent boot actions' do
    recipe do
      resource = Chef::Resource.resource_for_node(:ntp_service, node).new('default', run_context)
      resource.action [:enable, :disable]
      run_context.resource_collection.insert(resource)
    end
    it { is_expected.to enable_service('ntpsec') }
    it { is_expected.to disable_service('ntpsec') }
    it { is_expected.not_to stop_service('ntpsec') }
  end

  context 'when retaining data' do
    recipe do
      resource = Chef::Resource.resource_for_node(:ntp_service, node).new('default', run_context)
      resource.preserve_data true
      resource.action :delete
      run_context.resource_collection.insert(resource)
    end
    it { is_expected.to remove_package('ntpsec') }
    it { is_expected.not_to delete_directory('/var/lib/ntpsec') }
    it { is_expected.not_to delete_directory('/var/log/ntpsec') }
  end
end
