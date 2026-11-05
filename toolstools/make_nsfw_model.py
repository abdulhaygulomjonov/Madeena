"""GantMan/nsfw_model (MIT, MobileNetV2 224x224, ~93%) ni TFLite'ga o'tkazadi -> native/nsfw.tflite"""
import glob, io, json, os, sys, urllib.request, zipfile

import numpy as np
import tensorflow as tf

API = "https://api.github.com/repos/GantMan/nsfw_model/releases/tags/1.1.0"
req = urllib.request.Request(API, headers={"User-Agent": "madeena"})
rel = json.load(urllib.request.urlopen(req))
assets = rel.get("assets", [])
print("assets:", [a["name"] for a in assets])
pick = None
for key in ("mobilenet_v2_140_224", "mobilenet"):
    for a in assets:
        n = a["name"].lower()
        if key in n and "web" not in n and "quant" not in n and "inception" not in n:
            pick = a
            break
    if pick:
        break
if not pick:
    sys.exit("MobileNet model topilmadi: " + str([a["name"] for a in assets]))
print("yuklanmoqda:", pick["name"])
data = urllib.request.urlopen(urllib.request.Request(pick["browser_download_url"], headers={"User-Agent": "madeena"})).read()
os.makedirs("m", exist_ok=True)
if pick["name"].lower().endswith(".zip"):
    zipfile.ZipFile(io.BytesIO(data)).extractall("m")
else:
    open(os.path.join("m", pick["name"]), "wb").write(data)

sm = [os.path.dirname(p) for p in glob.glob("m/**/saved_model.pb", recursive=True)]
h5 = glob.glob("m/**/*.h5", recursive=True)
print("saved_model:", sm, "h5:", h5)
if sm:
    conv = tf.lite.TFLiteConverter.from_saved_model(sm[0])
elif h5:
    import tensorflow_hub as hub
    model = tf.keras.models.load_model(h5[0], custom_objects={"KerasLayer": hub.KerasLayer}, compile=False)
    conv = tf.lite.TFLiteConverter.from_keras_model(model)
else:
    sys.exit("Model fayli topilmadi")
tfl = conv.convert()
os.makedirs("native", exist_ok=True)
open("native/nsfw.tflite", "wb").write(tfl)

it = tf.lite.Interpreter(model_content=tfl)
it.allocate_tensors()
i, o = it.get_input_details()[0], it.get_output_details()[0]
print("kirish:", i["shape"], i["dtype"], "chiqish:", o["shape"])
assert list(o["shape"])[-1] == 5, "5 sinf kutilgan edi"
it.set_tensor(i["index"], np.random.rand(*i["shape"]).astype(i["dtype"]))
it.invoke()
print("sinov:", it.get_tensor(o["index"]))
print("tayyor: native/nsfw.tflite", len(tfl) // 1024, "KB")
