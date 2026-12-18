import { createClient } from '@supabase/supabase-js';

const supabase = createClient(
  'https://tbwizuylvjsckudxcfwd.supabase.co',
  'sb_publishable_0fZX79f60ICu49RsHlNFUw_QMa1M_r4'
);

(async () => {
  console.log('Fetching users from database...\n');
  
  const { data, error } = await supabase
    .from('users')
    .select('id, phone_number, username, account_balance, total_winnings')
    .limit(15);
  
  if (error) {
    console.error('Error:', error);
    process.exit(1);
  }
  
  if (!data || data.length === 0) {
    console.log('No users found in database');
    process.exit(1);
  }
  
  console.log(`Found ${data.length} users:\n`);
  data.forEach((u, i) => {
    console.log(`${i + 1}. ${u.username || 'N/A'}`);
    console.log(`   Phone: ${u.phone_number}`);
    console.log(`   Balance: KSH ${u.account_balance}`);
    console.log(`   Total Winnings: KSH ${u.total_winnings || 0}\n`);
  });
})().catch(err => {
  console.error('Fatal error:', err);
  process.exit(1);
});
