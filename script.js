const MENU = [
  {id:"M001",name:"Coffee",cat:"Drinks",price:20,veg:true,on:true},
  {id:"M002",name:"Cold Coffee",cat:"Drinks",price:40,veg:true,on:true},
  {id:"M003",name:"Fruit Juice",cat:"Drinks",price:45,veg:true,on:true},
  {id:"M004",name:"Lime Soda",cat:"Drinks",price:25,veg:true,on:true},
  {id:"M005",name:"Soft Drink",cat:"Drinks",price:30,veg:true,on:true},
  {id:"M006",name:"Tea",cat:"Drinks",price:10,veg:true,on:true},
  {id:"M007",name:"Chicken Biryani",cat:"Meals",price:110,veg:false,on:true},
  {id:"M008",name:"Chole Bhature",cat:"Meals",price:70,veg:true,on:true},
  {id:"M009",name:"Idli (2 pcs)",cat:"Meals",price:30,veg:true,on:true},
  {id:"M010",name:"Masala Dosa",cat:"Meals",price:50,veg:true,on:true},
  {id:"M011",name:"Pav Bhaji",cat:"Meals",price:60,veg:true,on:true},
  {id:"M012",name:"Poha",cat:"Meals",price:25,veg:true,on:true},
  {id:"M013",name:"Upma",cat:"Meals",price:25,veg:true,on:true},
  {id:"M014",name:"Veg Biryani",cat:"Meals",price:80,veg:true,on:true},
  {id:"M015",name:"Veg Fried Rice",cat:"Meals",price:70,veg:true,on:true},
  {id:"M016",name:"Veg Noodles",cat:"Meals",price:65,veg:true,on:true},
  {id:"M017",name:"Veg Thali",cat:"Meals",price:90,veg:true,on:true},
  {id:"M018",name:"French Fries",cat:"Snacks",price:40,veg:true,on:true},
  {id:"M019",name:"Grilled Sandwich",cat:"Snacks",price:50,veg:true,on:true},
  {id:"M020",name:"Gulab Jamun",cat:"Snacks",price:30,veg:true,on:true},
  {id:"M021",name:"Ice Cream",cat:"Snacks",price:35,veg:true,on:true},
  {id:"M022",name:"Samosa",cat:"Snacks",price:15,veg:true,on:true},
  {id:"M023",name:"Vada Pav",cat:"Snacks",price:20,veg:true,on:true},
  {id:"M024",name:"Veg Puff",cat:"Snacks",price:25,veg:true,on:true},
  {id:"M025",name:"Veg Sandwich",cat:"Snacks",price:35,veg:true,on:true}
];
const ICON = {Drinks:"🥤",Meals:"🍛",Snacks:"🥪"};
let cart = {}, cat = "All";
const $ = id => document.getElementById(id);

function render(){
  const q = $("q").value.toLowerCase();
  $("grid").innerHTML = MENU.filter(m =>
    m.name.toLowerCase().includes(q) &&
    (cat==="All" || (cat==="Veg" ? m.veg : m.cat===cat))
  ).map(m => `
    <div class="item ${m.on?"":"off"}">
      <div class="emoji">${ICON[m.cat]}</div>
      <h4>${m.name}</h4>
      <div class="row"><span>${m.cat}</span><span class="dot ${m.veg?"v":"n"}" title="${m.veg?"Veg":"Non-veg"}"></span></div>
      <div class="price">₹${m.price}</div>
      <button class="add" ${m.on?"":"disabled"} onclick="add('${m.id}')">${m.on?"Add to cart":"Unavailable"}</button>
    </div>`).join("") || "<p>No items found.</p>";
}
document.querySelectorAll(".chip").forEach(c => c.onclick = () => {
  document.querySelectorAll(".chip").forEach(x => x.classList.remove("on"));
  c.classList.add("on"); cat = c.dataset.c; render();
});
$("q").oninput = render;

function add(id){ cart[id] = (cart[id]||0)+1; drawCart(); }
function chg(id,d){ cart[id]+=d; if(cart[id]<=0) delete cart[id]; drawCart(); }
function toggleCart(){ $("drawer").classList.toggle("open"); $("done").style.display="none"; }
function total(){ return Object.entries(cart).reduce((s,[id,q]) => s + MENU.find(m=>m.id===id).price*q, 0); }
function drawCart(){
  const e = Object.entries(cart);
  $("cnt").textContent = e.reduce((s,[,q])=>s+q,0);
  $("empty").style.display = e.length ? "none" : "block";
  $("total").textContent = total();
  $("list").innerHTML = e.map(([id,q]) => { const m = MENU.find(x=>x.id===id);
    return `<li><span>${m.name}<br><small>₹${m.price} × ${q}</small></span>
    <span class="q"><button onclick="chg('${id}',-1)">−</button> ${q} <button onclick="chg('${id}',1)">+</button></span></li>`; }).join("");
}
function place(){
  if(!Object.keys(cart).length) return alert("Add some items first.");
  if(!$("name").value.trim()) return alert("Please enter your name.");
  const orders = JSON.parse(localStorage.getItem("canteenWebOrders")||"[]");
  const id = "ORD" + String(orders.length+1).padStart(5,"0");
  orders.push({id, name:$("name").value.trim(), items:cart, total:total(), payment:$("pay").value, time:new Date().toISOString()});
  localStorage.setItem("canteenWebOrders", JSON.stringify(orders));
  $("done").innerHTML = `✔ Order <b>${id}</b> placed!<br>Pay ₹${total()} by ${$("pay").value} at the counter.`;
  $("done").style.display = "block";
  cart = {}; drawCart();
}
render(); drawCart();
