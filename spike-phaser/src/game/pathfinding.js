// pathfinding.js
// ---------------------------------------------------------------------------
// A* pathfinding on the tile grid.
//
// A* explores tiles starting from the start tile, always continuing from the
// tile that looks most promising: (distance walked so far) + (a guess of the
// distance still to go). The first time it reaches the goal, it has found
// the shortest route.
//
// Moves are allowed in 8 directions. A diagonal move is only allowed if both
// tiles beside it are free, so walkers never squeeze between two corners.
// ---------------------------------------------------------------------------

const DIRECTIONS = [
    { dx: 1, dy: 0 }, { dx: -1, dy: 0 }, { dx: 0, dy: 1 }, { dx: 0, dy: -1 },
    { dx: 1, dy: 1 }, { dx: 1, dy: -1 }, { dx: -1, dy: 1 }, { dx: -1, dy: -1 }
];

// Guess of the remaining cost (the "octile distance").
function estimate (ax, ay, bx, by)
{
    const dx = Math.abs(ax - bx);
    const dy = Math.abs(ay - by);

    return (dx + dy) + (Math.SQRT2 - 2) * Math.min(dx, dy);
}

// map:   the object from createMap() (we only use map.isWalkable and map.size)
// start: { gx, gy }   goal: { gx, gy }
// Returns an array of tiles from start to goal (both included),
// or null if the goal cannot be reached.
export function findPath (map, start, goal)
{
    if (!map.isWalkable(goal.gx, goal.gy))
    {
        return null;
    }

    const key = (gx, gy) => gy * map.size + gx;

    const open = [ { gx: start.gx, gy: start.gy, f: 0 } ];   // tiles to look at
    const closed = new Set();                                // tiles already done
    const costSoFar = new Map([ [ key(start.gx, start.gy), 0 ] ]);
    const cameFrom = new Map();                              // for walking back

    while (open.length > 0)
    {
        // Take the open tile with the lowest score.
        // (A simple loop is fast enough for a 14 x 14 map.)
        let bestIndex = 0;

        for (let i = 1; i < open.length; i++)
        {
            if (open[i].f < open[bestIndex].f)
            {
                bestIndex = i;
            }
        }

        const current = open.splice(bestIndex, 1)[0];
        const currentKey = key(current.gx, current.gy);

        // Reached the goal: follow cameFrom back to the start.
        if (current.gx === goal.gx && current.gy === goal.gy)
        {
            const path = [ { gx: current.gx, gy: current.gy } ];
            let k = currentKey;

            while (cameFrom.has(k))
            {
                const previous = cameFrom.get(k);
                path.unshift({ gx: previous.gx, gy: previous.gy });
                k = key(previous.gx, previous.gy);
            }

            return path;
        }

        if (closed.has(currentKey))
        {
            continue;
        }

        closed.add(currentKey);

        for (const { dx, dy } of DIRECTIONS)
        {
            const nx = current.gx + dx;
            const ny = current.gy + dy;

            if (!map.isWalkable(nx, ny))
            {
                continue;
            }

            const diagonal = dx !== 0 && dy !== 0;

            // No corner cutting.
            if (diagonal && (!map.isWalkable(current.gx + dx, current.gy) || !map.isWalkable(current.gx, current.gy + dy)))
            {
                continue;
            }

            const newCost = costSoFar.get(currentKey) + (diagonal ? Math.SQRT2 : 1);
            const nKey = key(nx, ny);

            if (newCost < (costSoFar.has(nKey) ? costSoFar.get(nKey) : Infinity))
            {
                costSoFar.set(nKey, newCost);
                cameFrom.set(nKey, { gx: current.gx, gy: current.gy });
                open.push({ gx: nx, gy: ny, f: newCost + estimate(nx, ny, goal.gx, goal.gy) });
            }
        }
    }

    return null;
}
