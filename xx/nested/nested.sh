
shopt -s expand_aliases && source ~/.bashrc
echo "------------------------------"
echo "NODE_OPTIONS= xx tools -- docker -- present a b c"
NODE_OPTIONS= xx tools -- docker -- present a b c
echo "------------------------------"
echo "NODE_OPTIONS= xx 2 -- 2 -- 3 a b c"
NODE_OPTIONS= xx 2 -- 2 -- 3 a b c
echo "------------------------------"
echo "NODE_OPTIONS= xx tools x -- docker y z -- present a b c"
NODE_OPTIONS= xx tools x -- docker y z -- present a b c
echo "------------------------------"
echo "NODE_OPTIONS= xx tools -- docker -- present a b c -- not used"
NODE_OPTIONS= xx tools -- docker -- present a b c -- not used
echo "------------------------------"
echo "NODE_OPTIONS= xx --config xx.ts tools -- docker -- present a b c"
NODE_OPTIONS= xx --config xx.ts tools -- docker -- present a b c
echo "------------------------------"
echo "NODE_OPTIONS= xx --config tools docker -- present a b c"
NODE_OPTIONS= xx --config tools docker -- present a b c
echo "------------------------------"
echo "NODE_OPTIONS= xx --config tools/docker present a b c"
NODE_OPTIONS= xx --config tools/docker present a b c
