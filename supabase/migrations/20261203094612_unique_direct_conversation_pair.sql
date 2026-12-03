create unique index if not exists conversations_participant_pair_unique
on public.conversations (participant_1, participant_2);
