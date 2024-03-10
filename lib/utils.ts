import { List } from "./types.ts"

const textEncoder = new TextEncoder();

const print_e = (arg: any) => {
  Deno.stderr.writeSync(
    textEncoder.encode(String(arg)),
  );
};

export const puts_e = (...args: any[]) => {
  for (let arg of args) {
    print_e(String(arg) + "\n");
  }
};

// --------------------------------

export function notYetImpl(...args: any[]) {
  const msg = "Not yet implemented" +
    args
      .map(arg => ` (${ Deno.inspect(arg) })`)
      .join("");
  return new Error(msg);
}

export function invalidType(...args: any[]) {
  const msg = "Invalid type" +
    args
      .map(arg => ` (${ Deno.inspect(arg) }: ${typeof arg})`)
      .join("");
  return new Error(msg);
}

// --------------------------------

const _parseJson = (json: string): [List, number] => {
  let pos = 1;
  const xs = new List();

  while (pos <= json.length - 1) {
    const rest = json.slice(pos);

    if (rest[0] == "[") {
      const [childXs, size] = _parseJson(rest);
      xs.push(childXs);
      pos += size;
    } else if (rest[0] == "]") {
      pos++;
      break;
    } else if (
      rest[0] == " " ||
      rest[0] == "\n" ||
      rest[0] == ","
    ) {
      pos++;
    } else if (rest.match(/^(-?\d+)/)) {
      const m1 = RegExp.$1;
      xs.push(parseInt(m1));
      pos += m1.length;
    } else if (rest.match(/^"(.*?)"/)) {
      const m1 = RegExp.$1;
      xs.push(m1);
      pos += m1.length + 2;
    } else {
      throw notYetImpl(xs);
    }
  }
  return [xs, pos];
};

const parseJson = (json: string): List => {
  const jsonWithoutComment = json.split("\n")
        .filter((line: string) => ! /^ *\/\//.test(line))
        .join("\n");
  const root = _parseJson(jsonWithoutComment);
  return root[0];
};

export class MrclJson {
  static parse(json: string): List {
    return parseJson(json);
  }

  static prettyPrint(xs: List): void {
    console.log(
      JSON.stringify(
        xs.toPlain()
      )
    );
  }
}
