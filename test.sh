#!/bin/bash

set -o nounset

readonly TEST_COMMON_DIR="test_common"
readonly TEMP_DIR=z_tmp

readonly MAX_ID_JSON=8
readonly MAX_ID_LEX=3

ERRS=""

# --------------------------------

run_test_json() {
  local infile="$1"; shift

  # cat $infile | $RUNNER_CMD test/test_json.fs
  deno run --allow-read test/test_json.ts $infile
}

run_lex() {
  local infile="$1"; shift
  local outfile="$1"; shift

  deno run --allow-read mrcl_lexer.ts $infile > $outfile
}

run_parse() {
  local infile="$1"; shift
  local outfile="$1"; shift

  deno run --allow-read mrcl_parser.ts $infile > $outfile
}

run_codegen() {
  local infile="$1"; shift
  local outfile="$1"; shift

  NO_COLOR= \
    deno run --allow-read mrcl_codegen.ts $infile > $outfile
}

# --------------------------------

postproc() {
  local stage="$1"; shift

  if [ "$ERRS" = "" ]; then
    echo "${stage}: ok"
  else
    echo "----"
    echo "FAILED: ${ERRS}" | sed -e 's/,/\n  /g'
    exit 1
  fi
}

get_ids() {
  local max_id="$1"; shift

  if [ $# -eq 1 ]; then
    echo "$1"
  else
    seq 1 $max_id
  fi
}

# --------------------------------

test_json_nn() {
  local nn="$1"; shift

  echo "case ${nn}"

  local input_file="${TEST_COMMON_DIR}/json/${nn}.json"
  local temp_json_file="${TEMP_DIR}/test.json"
  local exp_file="${TEST_COMMON_DIR}/json/${nn}.json"

  run_test_json $input_file > $temp_json_file
  if [ $? -ne 0 ]; then
    echo >&2
    echo "json >>$(cat -A $temp_json_file)<<" >&2
    ERRS="${ERRS},${nn}_json"
    return
  fi

  # ruby ${TEST_COMMON_DIR}/diff.rb json-fmt $exp_file $temp_json_file
  ruby test/diff.rb json-fmt $exp_file $temp_json_file
  if [ $? -ne 0 ]; then
    # meld $exp_file $temp_json_file &

    ERRS="${ERRS},json_${nn}_diff"
    return
  fi
}

test_json() {
  local ids="$(get_ids $MAX_ID_JSON "$@")"

  for id in $ids; do
    test_json_nn $(printf "%02d" $id)
  done
}

# --------------------------------

test_lex_nn() {
  local nn="$1"; shift

  echo "case ${nn}"

  local input_file="${TEST_COMMON_DIR}/lex/${nn}.vg.txt"
  local temp_tokens_file="${TEMP_DIR}/test.tokens.txt"
  local exp_file="${TEST_COMMON_DIR}/lex/exp_${nn}.txt"

  run_lex $input_file $temp_tokens_file
  if [ $? -ne 0 ]; then
    ERRS="${ERRS},lex_${nn}_lex"
    return
  fi

  ruby test_common/diff.rb text $exp_file $temp_tokens_file
  if [ $? -ne 0 ]; then
    # meld $exp_file $temp_tokens_file &

    ERRS="${ERRS},lex_${nn}_diff"
    return
  fi
}

test_lex() {
  local ids="$(get_ids $MAX_ID_LEX "$@")"

  for id in $ids; do
    test_lex_nn $(printf "%02d" $id)
  done
}

# --------------------------------

test_compile_nn() {
  local nn="$1"; shift

  echo "case ${nn}"

  local src_file="test_common/compile/${nn}.vg.txt"
  local temp_tokens_file="${TEMP_DIR}/z_test.tokens.txt"
  local temp_vgt_file="${TEMP_DIR}/test.vgt.json"
  local temp_vga_file="${TEMP_DIR}/test.vga.txt"
  local exp_file="test_common/compile/exp_${nn}.vga.txt"
  local diff_file="${TEMP_DIR}/test_compile_${nn}.diff"

  run_lex $src_file $temp_tokens_file
  run_parse $temp_tokens_file $temp_vgt_file
  run_codegen $temp_vgt_file $temp_vga_file

  ruby test_common/diff.rb asm $exp_file $temp_vga_file > $diff_file

  local num_lines=$(wc -l ${diff_file} | cut -d " " -f 1)
  if [ $num_lines -ne 0 ]; then
    ERRS="${ERRS},compile_${nn}_diff"
    echo "test_compile ${nn} failed. For detail, run: " >&2
    echo "  cat ${diff_file}" >&2
    echo "" >&2
  fi
}

test_compile() {
  local nn=

  if [ $# -ge 1 ]; then
    nn="$(printf "%02d" $1)"
    test_compile_nn "$nn"
  else
    for n in $(seq 1 27); do
      nn="$(printf "%02d" $n)"
      test_compile_nn $nn
    done
  fi
}

test_all() {
  echo "==== json ===="
  test_json
  if [ $? -ne 0 ]; then
    ERRS="${ERRS},all_json"
    return
  fi

  echo "==== compile ===="
  test_compile
}

# --------------------------------

container_main() {
  local cmd=
  if [ $# -ge 1 ]; then
    cmd="$1"; shift
  else
    cmd="show_tasks"
  fi

  case $cmd in
    json | j* )      #task: Run json tests
      test_json "$@"
      postproc "json"

  ;; lex | l* )      #task: Run lex tests
      test_lex "$@"
      postproc "lex"

  ;; compile | c* )  #task: Run compile tests
      test_compile "$@"
      postproc "compile"

  ;; all | a* )      #task: Run all tests
      test_all
      postproc "all"

  ;; * )
      echo "Tasks:"
      grep '#task: ' $0 | grep -v grep
      ;;
  esac
}

# --------------------------------

in_container() {
  env | grep --quiet IN_CONTAINER
}

if (in_container); then
  container_main "$@"
else
  # Run in container
  ./docker.sh run bash test.sh "$@"
fi
