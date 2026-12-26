import ipaddress
import unittest

from configure import configuration, BLOCK


class RelayTests(unittest.TestCase):
    def test_ipv4_and_tls(self):
        prod = configuration('rtc.example.org', '10.0.1.2', '8.8.8.8', 'a' * 64, True)
        self.assertIn('external-ip=8.8.8.8/10.0.1.2\n', prod)
        self.assertIn('tls-listening-port=5349\n', prod)
        self.assertNotIn('allow-loopback-peers', prod)
        self.assertNotIn('no-auth', prod)
        self.assertIn('use-auth-secret\n', prod)
        self.assertIn('no-cli\n', prod)
        self.assertIn('total-quota=128\n', prod)
        simple = configuration('rtc.example.org', '8.8.8.8', '8.8.8.8', 'a' * 64, False)
        self.assertIn('no-tls\n', simple)
        self.assertNotIn('external-ip=', simple)

    def test_blocked_networks(self):
        for peer in ('10.0.0.1', '100.100.100.200', '127.0.0.1', '172.16.1.2',
                     '192.168.1.1', '169.254.169.254', '168.63.129.16',
                     '224.0.0.1', '::1', '::ffff:127.0.0.1', 'fd00:ec2::254'):
            self.assertTrue(any(ipaddress.ip_address(peer) in ipaddress.ip_network(n)
                                for n in BLOCK), peer)

    def test_reject_insecure_settings(self):
        for host, ip, key in (('rtc.example.org', '8.8.8.8', 'short'),
                              ('rtc.example.org\nno-auth', '8.8.8.8', 'b' * 64),
                              ('rtc.example.org', '127.0.0.1', 'a' * 64)):
            with self.assertRaises(ValueError):
                configuration(host, ip, ip, key, True)


if __name__ == '__main__':
    unittest.main()
