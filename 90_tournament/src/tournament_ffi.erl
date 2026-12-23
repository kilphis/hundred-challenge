-module(tournament_ffi).
-export([now_ms/0, rand_hex/1, unique/0]).

now_ms() -> erlang:system_time(millisecond).

rand_hex(Bytes) ->
    Bin = crypto:strong_rand_bytes(Bytes),
    string:lowercase(binary:encode_hex(Bin)).

unique() -> erlang:unique_integer([positive]).
