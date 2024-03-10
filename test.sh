#!/bin/bash

set -o nounset

readonly TMP_DIR=z_tmp

ERRS=""

# --------------------------------

run_lexer() {
  local infile="$1"; shift
  local outfile="$1"; shift

  deno run --allow-read mrcl_lexer.ts $infile > $outfile
}

run_parser() {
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

# --------------------------------

test_compile_nn() {
  local nn="$1"; shift

  echo "case ${nn}"

  local src_file="test_common/compile/${nn}.vg.txt"
  local temp_tokens_file="${TMP_DIR}/z_test.tokens.txt"
  local temp_vgt_file="${TMP_DIR}/test.vgt.json"
  local temp_vga_file="${TMP_DIR}/test.vga.txt"
  local exp_file="test_common/compile/exp_${nn}.vga.txt"
  local diff_file="${TMP_DIR}/test_compile_${nn}.diff"

  run_lexer $src_file $temp_tokens_file
  run_parser $temp_tokens_file $temp_vgt_file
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
  # echo "==== deno test ===="
  # deno test || ERRS="${ERRS},deno_test"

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
    compile | c* )  #task: Run compile tests
      test_compile "$@"
      postproc "compile"

  ;; all | a* )     #task: Run all tests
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
