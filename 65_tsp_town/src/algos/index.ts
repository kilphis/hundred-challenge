import type { AlgoId } from "../defs";
import type { Algo } from "../geo";
import { aco } from "./aco";
import { ga } from "./ga";
import { nn2opt } from "./nn2opt";
import { sa } from "./sa";

export const ALGOS: Record<AlgoId, (D: Float64Array, n: number) => Algo> = { nn2opt, sa, ga, aco };
