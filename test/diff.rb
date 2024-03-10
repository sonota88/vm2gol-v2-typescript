# coding: utf-8

# test_common/diff.rb が json-fmt に対応するようになるまで暫定でこっちを使う

require "json"

Encoding.default_external = "utf-8"
Encoding.default_internal = "utf-8"

C_MINUS = "\e[0;31m" # red
C_PLUS  = "\e[0;32m" # green
C_AT    = "\e[0;34m" # blue
C_RESET = "\e[m"

def file_read(path)
  File.open(path) { |f| f.read }
end

def diff(path_exp, path_act)
  out = `diff -u #{path_exp} #{path_act}`

  exit 0 if out.empty?

  out.lines.each{ |line|
    case line
    when /^ /
      print line
    when /^-/
      print C_MINUS + line + C_RESET
    when /^\+/
      print C_PLUS  + line + C_RESET
    when /^@/
      print C_AT    + line + C_RESET
    else
      print line
    end
  }

  exit 1
end

def remove_blank_line(infile, outfile)
  cmd = "cat #{infile}"
  cmd += ' | egrep -v \'^ *$\'' # Remove blank lines
  cmd += " > #{outfile}"
  system cmd
end

def format_json(infile, outfile)
  json = file_read(infile)
  begin
    data = JSON.parse(json)
    File.open(outfile, "wb") { |f| f.print JSON.pretty_generate(data) }
  rescue JSON::ParserError => e
    $stderr.puts "failed to parse JSON:"
    $stderr.print json.gsub("\n", "(LF)\n")
    $stderr.print "(EOF)\n"
    raise e
  end
end

def remove_builtins(lines)
  new_lines = []
  in_builtins = false

  lines.each do |line|
    case line
    when /^#>builtins/
      in_builtins = true
    when /^#<builtins/
      in_builtins = false
    else
      unless in_builtins
        new_lines << line
      end
    end
  end

  new_lines
end

def filter_asm(infile, outfile)
  lines =
    remove_builtins(file_read(infile).each_line)
    .map do |line|
      if /^(.+?) *# .*$/ =~ line
        $1 + "\n"
      else
        line
      end
    end
    .reject { |line| /^ *$/ =~ line }

  File.open(outfile, "wb") { |f| f.print lines.join }
end

# --------------------------------

type, exp, act = ARGV

exp_tmp = "z_tmp/vg_exp.txt"
act_tmp = "z_tmp/vg_act.txt"

case type
when "text", "json"
  remove_blank_line exp, exp_tmp
  remove_blank_line act, act_tmp
when "json-fmt"
  format_json exp, exp_tmp
  format_json act, act_tmp
when "asm"
  filter_asm exp, exp_tmp
  filter_asm act, act_tmp
else
  raise "not_yet_impl"
end

diff exp_tmp, act_tmp
