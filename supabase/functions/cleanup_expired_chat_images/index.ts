/// <reference lib="deno.ns" />
import { serve } from 'https://deno.land/std@0.203.0/http/server.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.10.0?target=deno';

const batchSize = 100;

serve(async (req: Request) => {
  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!supabaseUrl || !serviceRoleKey) {
    return new Response('Supabase environment variables are not set.', {
      status: 500,
    });
  }
  if (req.headers.get('Authorization') !== `Bearer ${serviceRoleKey}`) {
    return new Response('Unauthorized', { status: 401 });
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false },
  });
  const cutoff = new Date(Date.now() - 10 * 24 * 60 * 60 * 1000).toISOString();
  let cleanedCount = 0;

  while (true) {
    const { data: messages, error: queryError } = await supabase
      .from('direct_messages')
      .select('id, image_path')
      .lt('created_at', cutoff)
      .not('image_path', 'is', null)
      .limit(batchSize);

    if (queryError) {
      console.error('Unable to query expired direct-chat images:', queryError);
      return Response.json({ error: queryError.message }, { status: 500 });
    }
    if (!messages?.length) break;

    const paths = messages
      .map((message) => message.image_path)
      .filter((path): path is string => typeof path === 'string' && path.length > 0);
    if (paths.length > 0) {
      const { error: storageError } = await supabase.storage
        .from('direct-chat-images')
        .remove(paths);
      if (storageError) {
        console.error('Unable to remove expired direct-chat images:', storageError);
        return Response.json({ error: storageError.message }, { status: 500 });
      }
    }

    const ids = messages.map((message) => message.id);
    const { error: updateError } = await supabase
      .from('direct_messages')
      .update({ image_url: null, image_path: null })
      .in('id', ids);
    if (updateError) {
      console.error('Unable to clear expired direct-chat image fields:', updateError);
      return Response.json({ error: updateError.message }, { status: 500 });
    }

    cleanedCount += messages.length;
  }

  return Response.json({ cleaned: cleanedCount });
});
