import Foundation

/// 标准普通话音节表 + 切分（全拼 / 简拼）。
public enum PinyinSyllables {
    /// 全部合法音节（不带声调）。
    public static let all: Set<String> = [
        "a","o","e","ai","ei","ao","ou","an","en","ang","eng","er",
        "ba","bo","bai","bei","bao","ban","ben","bang","beng","bi","bie","biao","bian","bin","bing","bu",
        "pa","po","pai","pei","pao","pou","pan","pen","pang","peng","pi","pie","piao","pian","pin","ping","pu",
        "ma","mo","me","mai","mei","mao","mou","man","men","mang","meng","mi","mie","miao","miu","mian","min","ming","mu",
        "fa","fo","fei","fou","fan","fen","fang","feng","fu",
        "da","de","dai","dei","dao","dou","dan","den","dang","deng","dong","di","die","diao","diu","dian","ding","du","duo","dui","duan","dun",
        "ta","te","tai","tei","tao","tou","tan","tang","teng","tong","ti","tie","tiao","tian","ting","tu","tuo","tui","tuan","tun",
        "na","ne","nai","nei","nao","nou","nan","nen","nang","neng","nong","ni","nie","niao","niu","nian","nin","niang","ning","nu","nuo","nui","nuan","nun","nv","nve",
        "la","le","lai","lei","lao","lou","lan","lang","leng","long","li","lia","lie","liao","liu","lian","lin","liang","ling","lu","luo","lui","luan","lun","lv","lve",
        "ga","ge","gai","gei","gao","gou","gan","gen","gang","geng","gong","gu","gua","guo","guai","gui","guan","gun","guang",
        "ka","ke","kai","kei","kao","kou","kan","ken","kang","keng","kong","ku","kua","kuo","kuai","kui","kuan","kun","kuang",
        "ha","he","hai","hei","hao","hou","han","hen","hang","heng","hong","hu","hua","huo","huai","hui","huan","hun","huang",
        "ji","jia","jie","jiao","jiu","jian","jin","jiang","jing","jiong","ju","jue","juan","jun",
        "qi","qia","qie","qiao","qiu","qian","qin","qiang","qing","qiong","qu","que","quan","qun",
        "xi","xia","xie","xiao","xiu","xian","xin","xiang","xing","xiong","xu","xue","xuan","xun",
        "zhi","chi","shi","ri","zi","ci","si",
        "zha","zhe","zhai","zhei","zhao","zhou","zhan","zhen","zhang","zheng","zhong","zhu","zhua","zhuo","zhuai","zhui","zhuan","zhun","zhuang",
        "cha","che","chai","chao","chou","chan","chen","chang","cheng","chong","chu","chua","chuo","chuai","chui","chuan","chun","chuang",
        "sha","she","shai","shei","shao","shou","shan","shen","shang","sheng","shu","shua","shuo","shuai","shui","shuan","shun","shuang",
        "re","rao","rou","ran","ren","rang","reng","rong","ru","ruo","rui","ruan","run",
        "za","ze","zai","zei","zao","zou","zan","zen","zang","zeng","zong","zu","zuo","zui","zuan","zun",
        "ca","ce","cai","cao","cou","can","cen","cang","ceng","cong","cu","cuo","cui","cuan","cun",
        "sa","se","sai","sao","sou","san","sen","sang","seng","song","su","suo","sui","suan","sun",
        "ya","ye","yao","you","yan","yin","yang","ying","yong","yi","yu","yue","yuan","yun",
        "wa","wo","wai","wei","wan","wen","wang","weng","wu",
        "yo","ye","yue","yuan","nun","nve","lve","nv","lv",
        "ei","eng","ng","n","m","hm","hng",
    ]

    /// 声母（用于简拼）。
    public static let initials: Set<String> = [
        "b","p","m","f","d","t","n","l","g","k","h","j","q","x",
        "zh","ch","sh","r","z","c","s","y","w",
    ]

    /// 把连续拼音串切分为音节序列（动态规划，最长匹配优先）。
    /// 支持简拼：单个声母也可作为一个"音节"节点。返回所有可行切分中最优的一条。
    public static func segment(_ input: String) -> [String]? {
        let s = Array(input.lowercased())
        let n = s.count
        guard n > 0 else { return [] }
        // dp[i] = 切分 s[i...] 的最优路径（音节数最少 + 全拼优先）
        var dp: [[String]?] = Array(repeating: nil, count: n + 1)
        var cost: [Int] = Array(repeating: Int.max, count: n + 1)
        dp[n] = []
        cost[n] = 0
        var i = n - 1
        while i >= 0 {
            var best: [String]? = nil
            var bestCost = Int.max
            // 尝试从 i 开始长度 1...6 的子串
            for len in 1...min(6, n - i) {
                let sub = String(s[i..<(i + len)])
                let isFull = all.contains(sub)
                let isInitial = len <= 2 && initials.contains(sub)
                guard isFull || isInitial else { continue }
                guard let rest = dp[i + len] else { continue }
                // 全拼代价低，简拼代价高（鼓励完整音节）
                let c = cost[i + len] + (isFull ? 1 : 3)
                if c < bestCost {
                    bestCost = c
                    best = [sub] + rest
                }
            }
            dp[i] = best
            cost[i] = bestCost
            i -= 1
        }
        return dp[0]
    }
}