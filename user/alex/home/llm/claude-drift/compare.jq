def deep_merge($left; $right):
  if ($left | type) == "object" and ($right | type) == "object" then
    reduce ($right | keys_unsorted[]) as $key ($left;
      if has($key) then
        .[$key] = deep_merge(.[$key]; $right[$key])
      else
        .[$key] = $right[$key]
      end)
  else
    $right
  end;

def nest($key_list; $value):
  reduce ($key_list | reverse[]) as $key ($value; { ($key): . });

def expand:
  if type == "object" then
    reduce to_entries[] as $entry ({};
      deep_merge(.; nest($entry.key | split("."); ($entry.value | expand))))
  elif type == "array" then
    map(expand)
  else . end;

def path_label($path):
  $path | join(".");

def compare($declared; $live; $path):
  if ($declared | type) == "object" and ($live | type) == "object" then
    (($declared | keys_unsorted) + ($live | keys_unsorted) | unique) as $key_list
    | [
        $key_list[]
        | . as $key
        | if ($declared | has($key)) and ($live | has($key)) then
            compare($declared[$key]; $live[$key]; $path + [$key])
          elif ($declared | has($key)) then
            [ "missing " + path_label($path + [$key]) + " " + ($declared[$key] | @json) ]
          else
            [ "stale " + path_label($path + [$key]) + " " + ($live[$key] | @json) ]
          end
      ]
    | add // []
  elif ($declared | type) == "array" and ($live | type) == "array" then
    [
      $declared[]
      | . as $value
      | select(any($live[]; . == $value) | not)
      | "missing " + path_label($path) + " " + ($value | @json)
    ]
    + [
        $live[]
        | . as $value
        | select(any($declared[]; . == $value) | not)
        | "stale " + path_label($path) + " " + ($value | @json)
      ]
  elif $declared == $live then
    []
  else
    [ "different " + path_label($path) + " declared=" + ($declared | @json) + " live=" + ($live | @json) ]
  end;

def strip_owned:
  del(
    .["$schema"],
    .extraKnownMarketplaces,
    .disabledMcpjsonServers,
    .enabledPlugins,
    .autoMemoryEnabled
  );

compare(($declared[0] | strip_owned | expand); ($live[0] | strip_owned | expand); [])
| .[]
