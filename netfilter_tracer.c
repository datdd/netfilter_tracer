#include <linux/module.h>
#include <linux/kernel.h>
#include <linux/netfilter.h>
#include <linux/netfilter_ipv4.h>
#include <linux/netfilter_bridge.h>
#include <linux/ip.h>
#include <linux/inet.h>
#include <linux/errno.h>
#include <net/net_namespace.h>

#define TRACER_VERSION "2.0"
#define MAX_HOOK_NUM 4
#define MIN_HOOK_NUM 0

/* Module Parameters */
static int hook_num = NF_INET_FORWARD;
static int layer = 3;
static int proto = 1;
static char *src_ip = "";
static char *dst_ip = "";

module_param(hook_num, int, 0444);
MODULE_PARM_DESC(hook_num, "Netfilter Hook Number (0:PREROUTING, 1:INPUT, 2:FORWARD, 3:OUTPUT, 4:POSTROUTING)");

module_param(layer, int, 0444);
MODULE_PARM_DESC(layer, "Network Layer (3 for IPv4, 2 for Bridge)");

module_param(proto, int, 0444);
MODULE_PARM_DESC(proto, "Protocol to filter (e.g., 1=ICMP, 6=TCP, 17=UDP, 0=All)");

module_param(src_ip, charp, 0444);
MODULE_PARM_DESC(src_ip, "Source IP to filter (e.g., '192.168.1.2')");

module_param(dst_ip, charp, 0444);
MODULE_PARM_DESC(dst_ip, "Destination IP to filter (e.g., '192.168.4.2')");

/* Pre-compiled IP addresses for fast comparison */
static __be32 target_src_ip = 0;
static __be32 target_dst_ip = 0;

static struct nf_hook_ops nfho;

/* Function prototypes */
static unsigned int advanced_tracer_hook(void *priv, struct sk_buff *skb, const struct nf_hook_state *state);
static int validate_parameters(void);
static unsigned int convert_hook_number(int user_hook_num);
static const char *get_hook_name(unsigned int hook_num);

/**
 * @brief Packet processing hook - optimized for performance
 * @param priv Private data pointer
 * @param skb Socket buffer containing the packet
 * @param state Netfilter hook state
 * @return NF_ACCEPT if packet should be accepted, NF_DROP if dropped
 */
static unsigned int advanced_tracer_hook(void *priv, struct sk_buff *skb, const struct nf_hook_state *state)
{
    struct iphdr *iph;

    if (unlikely(!skb))
        return NF_ACCEPT;

    /* Get IP header based on protocol family */
    if (state->pf == NFPROTO_BRIDGE) {
        if (unlikely(skb->protocol != htons(ETH_P_IP)))
            return NF_ACCEPT;
        iph = (struct iphdr *)skb_network_header(skb);
    } else {
        iph = ip_hdr(skb);
    }

    if (unlikely(!iph))
        return NF_ACCEPT;

    /* Fast path filters - ordered by likelihood of mismatch */
    if (proto != 0 && iph->protocol != proto)
        return NF_ACCEPT;

    if (target_src_ip != 0 && iph->saddr != target_src_ip)
        return NF_ACCEPT;

    if (target_dst_ip != 0 && iph->daddr != target_dst_ip)
        return NF_ACCEPT;

    /* Log matching packet */
    pr_info("TRACE [Hook:%d PF:%d]: Proto=%d | Src: %pI4 -> Dst: %pI4 | Len: %d\n",
            state->hook, state->pf, iph->protocol,
            &iph->saddr, &iph->daddr, ntohs(iph->tot_len));

    return NF_ACCEPT;
}

/**
 * @brief Convert user-friendly hook number to netfilter enum value
 * @param user_hook_num User-friendly hook number (0-4)
 * @return Netfilter hook enum value
 */
static unsigned int convert_hook_number(int user_hook_num)
{
    switch (user_hook_num) {
    case 0:
        return NF_INET_PRE_ROUTING;
    case 1:
        return NF_INET_LOCAL_IN;
    case 2:
        return NF_INET_FORWARD;
    case 3:
        return NF_INET_LOCAL_OUT;
    case 4:
        return NF_INET_POST_ROUTING;
    default:
        pr_warn("Tracer: Invalid hook number %d, using FORWARD\n", user_hook_num);
        return NF_INET_FORWARD;
    }
}

/**
 * @brief Get human-readable hook name for logging
 * @param hook_num Netfilter hook enum value
 * @return Human-readable hook name
 */
static const char *get_hook_name(unsigned int hook_num)
{
    switch (hook_num) {
    case NF_INET_PRE_ROUTING:
        return "PREROUTING";
    case NF_INET_LOCAL_IN:
        return "INPUT";
    case NF_INET_FORWARD:
        return "FORWARD";
    case NF_INET_LOCAL_OUT:
        return "OUTPUT";
    case NF_INET_POST_ROUTING:
        return "POSTROUTING";
    default:
        return "UNKNOWN";
    }
}

/**
 * @brief Parameter validation function
 * @return 0 on success, negative error code on failure
 */
static int validate_parameters(void)
{
    if (hook_num < MIN_HOOK_NUM || hook_num > MAX_HOOK_NUM) {
        pr_err("Tracer: Invalid hook_num %d (must be %d-%d)\n", 
               hook_num, MIN_HOOK_NUM, MAX_HOOK_NUM);
        return -EINVAL;
    }

    if (layer != 2 && layer != 3) {
        pr_err("Tracer: Invalid layer %d (must be 2 or 3)\n", layer);
        return -EINVAL;
    }

    if (proto < 0 || proto > 255) {
        pr_err("Tracer: Invalid proto %d (must be 0-255)\n", proto);
        return -EINVAL;
    }

    return 0;
}

static int __net_init tracer_net_init(struct net *net)
{
    return nf_register_net_hook(net, &nfho);
}

static void __net_exit tracer_net_exit(struct net *net)
{
    nf_unregister_net_hook(net, &nfho);
}

static struct pernet_operations tracer_net_ops = {
    .init = tracer_net_init,
    .exit = tracer_net_exit,
};

/**
 * @brief Module initialization function
 * @return 0 on success, negative error code on failure
 */
static int __init adv_tracer_init(void)
{
    int ret;

    /* Validate parameters */
    ret = validate_parameters();
    if (ret)
        return ret;

    /* Convert IP strings to binary format for fast comparison */
    if (strlen(src_ip) > 0) {
        if (!in4_pton(src_ip, -1, (u8 *)&target_src_ip, -1, NULL)) {
            pr_err("Tracer: Invalid src_ip format: %s\n", src_ip);
            return -EINVAL;
        }
    }
    
    if (strlen(dst_ip) > 0) {
        if (!in4_pton(dst_ip, -1, (u8 *)&target_dst_ip, -1, NULL)) {
            pr_err("Tracer: Invalid dst_ip format: %s\n", dst_ip);
            return -EINVAL;
        }
    }

    /* Configure netfilter hook */
    nfho.hook = advanced_tracer_hook;
    nfho.hooknum = convert_hook_number(hook_num);
    nfho.pf = (layer == 2) ? NFPROTO_BRIDGE : NFPROTO_IPV4;
    nfho.priority = NF_IP_PRI_FIRST;

    /* Register the hook for all namespaces */
    ret = register_pernet_subsys(&tracer_net_ops);
    if (ret) {
        pr_err("Tracer: Failed to register pernet subsystem: %d\n", ret);
        return ret;
    }

    pr_info("Netfilter Tracer v%s Loaded | Hook:%s(%d) Layer:%s Proto:%d Src:%s Dst:%s\n",
            TRACER_VERSION, get_hook_name(nfho.hooknum), nfho.hooknum, 
            (layer == 2) ? "Bridge" : "IPv4", proto,
            strlen(src_ip) ? src_ip : "ALL",
            strlen(dst_ip) ? dst_ip : "ALL");

    return 0;
}

/**
 * @brief Module cleanup function
 */
static void __exit adv_tracer_exit(void)
{
    unregister_pernet_subsys(&tracer_net_ops);
    pr_info("Netfilter Tracer v%s Unloaded\n", TRACER_VERSION);
}

module_init(adv_tracer_init);
module_exit(adv_tracer_exit);

MODULE_LICENSE("GPL");
MODULE_AUTHOR("Embedded Engineer");
MODULE_DESCRIPTION("Dynamic Netfilter Packet Tracer with Advanced Filtering");
MODULE_VERSION(TRACER_VERSION);