// MathHelpers.as – utility functions used by stats UI.

int GetDuplicateCount(const uint[] &in arr) {
    if (arr.Length < 2) return 0;

    int dupes = 0;
    for (uint i = 1; i < arr.Length; i++)
        if (arr[i] == arr[i-1])
            dupes++;
    return dupes;
}

uint GetAverage(const uint[] &in arr) {
    if (arr.Length == 0) return 0;

    uint64 total = 0;
    for (uint i = 0; i < arr.Length; i++)
        total += arr[i];

    return uint(total / arr.Length);
}

uint GetMedian(const uint[] &in arr) {
    if (arr.Length == 0) return 0;

    uint n = arr.Length;
    uint mid = n / 2;

    if (n % 2 == 1)
        return arr[mid];

    return (arr[mid - 1] + arr[mid]) / 2;
}

// Consistency (IQR = Q3 - Q1). Array must already be sorted.
uint GetConsistencyIQR(const uint[] &in arr) {
    uint n = arr.Length;
    if (n < 4) return 0;  // not enough samples

    uint mid = n / 2;

    // ----- Q1 (median of lower half) -----
    uint q1;
    if (mid % 2 == 1)
        q1 = arr[mid / 2];
    else
        q1 = (arr[mid / 2 - 1] + arr[mid / 2]) / 2;

    // ----- Q3 (median of upper half) -----
    uint start = (n % 2 == 1 ? mid + 1 : mid);
    uint upperLen = n - start;

    uint q3;
    if (upperLen % 2 == 1)
        q3 = arr[start + upperLen / 2];
    else
        q3 = (arr[start + upperLen / 2 - 1] + arr[start + upperLen / 2]) / 2;

    // Consistency Index = Q3 - Q1
    return (q3 >= q1 ? q3 - q1 : 0);
}
