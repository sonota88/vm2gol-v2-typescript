import { FileReader } from "../lib/file_reader.ts"
import { MrclJson } from "../lib/utils.ts"

const json = await FileReader.readAll(Deno.args[0]);
const data = MrclJson.parse(json);
MrclJson.prettyPrint(data);
